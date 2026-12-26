"""Every fight in a recorded game (fightobs.lua).  python fights.py <out.json> <side> <infolog>[=<you_infolog with [HCL]>] ...
A round = deaths (movers, and buildings killed) within 900 elmos of each other's middle and 20 s, 250+ metal in all (linking neighbours instead chained 70% of a game's deaths into one).  For each: forces within 1200 at its start (meq = fighting worth, unit_stats.json),
what each side could bring within 10 / 20 / 30 s (straight line x 1.2 at top speed), labs + nanos within 1500, metal lost, buildings killed, whether the person ordered units there in the
25 s before, where the units that were in it are 30 s after the last death and what that cost the enemy in the next 60 s within 2000 of them."""
import sys,json,math,re,collections as C,bisect
ST=json.load(open(__file__.replace('\\','/').rsplit('/knowledge/',1)[0]+'/knowledge/combat/unit_stats.json')) if '/knowledge/' in __file__.replace('\\','/') else json.load(open('../../../combat/unit_stats.json'))
NOF={'corcv','corck','corcom','cornecro','coracv','corack','cormlv','corca','coraca','corvalk','corfink','corawac','armcom','armcv','armck','armca'}
def s(n,k,d=0): return ST.get(n,{}).get(k) or d
LAB=re.compile(r'^(cor|arm)(lab|vp|ap|alab|avp|aap|gant)$')
def load(p):
    U=C.defaultdict(dict); K=[]; B=[]
    for l in open(p,errors='replace'):
        i=l.find('[P')
        if i<0: continue
        k=l[i:i+4]; r=l[i+5:]
        if k=='[PU]':
            f,t,q=r.split(' ',2); d=U[int(f)].setdefault(int(t),{})
            for a in q.strip().split(';'): u,n,x,z=a.split(':'); d[int(u)]=(n,int(x),int(z))
        elif k=='[PK]': a=r.split(); K.append((int(a[0]),int(a[1]),int(a[2]),a[3],float(a[4]),float(a[5]),float(a[6])))
        elif k=='[PB]': a=r.split(); B.append((int(a[0]),a[1],int(a[2]),int(a[3]),a[4],float(a[5]),float(a[6]),float(a[7])))
    return U,K,B
def hcl(p):
    o=[]
    for l in open(p,errors='replace'):
        if '[HCL] cmd' not in l: continue
        d=dict(re.findall(r'(\w+)=(\S+)',l)); 
        try: o.append((int(d['f']),d['cmd'],int(d['n']),d['comp'],float(d['cx']),float(d['cz']),float(d['tx']),float(d['tz'])))
        except (KeyError,ValueError): pass
    return o
def run(p,side,cm):
    U,K,B=load(p); H=hcl(cm) if cm else []; fr=sorted(U); end=fr[-1]-150; foe=1-side
    born={}; D=[]; hist=[]
    for b in B:
        if b[1]=='+': born[b[3]]=b
        elif b[3] in born: n=born.pop(b[3]); D.append((b[0],b[2],b[3],b[4],n[5],n[6],n[7],1)); hist.append((n[0],b[0],b[2],b[4],n[5],n[6]))
    for n in born.values(): hist.append((n[0],10**9,n[2],n[4],n[5],n[6]))
    # a building of our own team that ends with no enemy fighter within 1000 is a reclaim, not a kill
    def at(f): return U[fr[max(0,bisect.bisect_right(fr,f)-1)]]
    def near(f,x,z,t,r): return [(u,*v) for u,v in at(f).get(t,{}).items() if v[0] not in NOF and math.hypot(v[1]-x,v[2]-z)<=r]
    ev=[(k[0],k[1],k[2],k[3],k[4],k[5],k[6],0) for k in K if k[0]<end]+[d for d in D if d[0]<end and near(d[0],d[4],d[5],1-d[1],900)]
    ev=[e for e in ev if e[7] or near(e[0],e[4],e[5],1-e[1],1300)]; ev.sort()
    G=[]; op=[]                 # rounds: a death joins the nearest open round (centre within 900, begun under 20 s ago, last death under 8 s ago)
    for e in ev:
        op=[g for g in op if e[0]-g['f']<=600 and e[0]-g['l']<=240]; b=None
        for g in op:
            d=math.hypot(g['x']/g['w']-e[4],g['z']/g['w']-e[5])
            if d<900 and (b is None or d<b[0]): b=(d,g)
        g=b[1] if b else dict(f=e[0],x=0,z=0,w=0,E=[])
        if not b: op.append(g); G.append(g)
        w=e[6]+1; g['l']=e[0]; g['x']+=e[4]*w; g['z']+=e[5]*w; g['w']+=w; g['E'].append(e)
    G=[g['E'] for g in G]
    out=[]
    hb=[b for b in B if b[1]=='+' and b[0]<600]; home={t:(sum(b[5] for b in hb if b[2]==t)/max(1,sum(b[2]==t for b in hb)),sum(b[6] for b in hb if b[2]==t)/max(1,sum(b[2]==t for b in hb))) for t in (0,1)}
    for g in G:
        tot=sum(e[6] for e in g)
        if tot<250: continue
        f0,f1=g[0][0],g[-1][0]; x=sum(e[4]*e[6] for e in g)/tot; z=sum(e[5]*e[6] for e in g)/tot
        R=dict(f0=f0,f1=f1,x=round(x),z=round(z),n=len(g)); pre=max(0,f0-90)
        for nm,t in (('my',side),('en',foe)): R[nm+'_army']=round(sum(s(v[0],'meq') for v in at(pre).get(t,{}).values() if v[0] not in NOF and not ST.get(v[0],{}).get('air')))
        hx,hz=home[side]; ex,ez=home[foe]; L=math.hypot(ex-hx,ez-hz); R['along']=round(((x-hx)*(ex-hx)+(z-hz)*(ez-hz))/L/L,2); R['off']=round(((x-hx)*(ez-hz)-(z-hz)*(ex-hx))/L)
        for nm,t in (('my',side),('en',foe)):
            a=at(pre).get(t,{}); inn=[];re_={10:0,20:0,30:0}
            for u,(n,ux,uz) in a.items():
                if n in NOF: continue
                m=s(n,'meq'); d=math.hypot(ux-x,uz-z)
                if d<=1200: inn.append((u,n,m)); continue
                if ST.get(n,{}).get('air'): continue
                v=s(n,'speed',60)
                for q in re_:
                    if (d-900)*1.2/v<=q: re_[q]+=m
            R[nm+'_v']=round(sum(q[2] for q in inn)); R[nm+'_comp']=dict(C.Counter(q[1] for q in inn).most_common(6)); 
            for q in re_: R['%s_r%d'%(nm,q)]=round(re_[q])
            bs=[h for h in hist if h[0]<=pre<h[1] and h[2]==t and math.hypot(h[4]-x,h[5]-z)<=1500]
            R[nm+'_labs']=sum(bool(LAB.match(h[3])) for h in bs); R[nm+'_nanos']=sum('nanotc' in h[3] for h in bs); R[nm+'_def']=round(sum(s(h[3],'meq') for h in bs if s(h[3],'dps_g')>0 and math.hypot(h[4]-x,h[5]-z)<=900))
            R[nm+'_lost']=round(sum(e[6] for e in g if e[1]==t and not e[7])); R[nm+'_blost']=round(sum(e[6] for e in g if e[1]==t and e[7])); R[nm+'_bn']=sum(1 for e in g if e[1]==t and e[7])
            if t==side:
                dead={e[2] for e in g}; surv=[q[0] for q in inn if q[0] not in dead]; R['surv']=len(surv); a2=at(f1+900).get(t,{}); P=[a2[u] for u in surv if u in a2 and not ST.get(a2[u][0],{}).get('air')]
                R['alive30']=len(P)
                if P:
                    X=sorted(q[1] for q in P)[len(P)//2]; Z=sorted(q[2] for q in P)[len(P)//2]; R['next']=(X,Z); R['fwd']=round(((X-x)*(ex-hx)+(Z-z)*(ez-hz))/L)
                    aft=[e for e in ev if f1<e[0]<=f1+1800 and math.hypot(e[4]-X,e[5]-Z)<2000]; R['aft_en']=round(sum(e[6] for e in aft if e[1]==foe)); R['aft_enb']=sum(1 for e in aft if e[1]==foe and e[7]); R['aft_my']=round(sum(e[6] for e in aft if e[1]==side))
        cs=[h for h in H if f0-750<=h[0]<=f1 and math.hypot(h[6]-x,h[7]-z)<1100]; R['ordered']=len(cs) if cm else None; R['ord_pre']=sum(h[0]<f0 for h in cs)
        aft=[h for h in H if f1<h[0]<=f1+900 and math.hypot(h[4]-x,h[5]-z)<1200]; R['aft_ord']=[(h[0]-f1,h[1],h[2],round(h[6]),round(h[7])) for h in aft][:4]
        out.append(R)
    out.sort(key=lambda r:r['f0']); return out
if __name__=='__main__':
    side=int(sys.argv[2]); A={}
    for a in sys.argv[3:]:
        p,_,c=a.partition('='); A[p]=run(p,side,c or None); print(p[-45:],len(A[p]),file=sys.stderr)
    json.dump(A,open(sys.argv[1],'w'))
