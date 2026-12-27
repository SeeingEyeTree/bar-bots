"""Every front of a side: who started it, what it left behind, what it drew, killed and lost, where new tanks went.   python .../fronts_events.py name=infolog[=orderlog] ... [--bot]
yours = share of the 15 s steps with an order of the user to 40-250% of its tanks within 900 of it.  1 front in a game is the main one (most tank-time)."""
import sys,os,re,math; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from fronts_track import *
TK=('corgator','corraid','corban','cormist','corlevlr','correap','cormabm')
def orders(p):
    L=[]
    for l in open(p,errors='replace'):
        if '[HCL] cmd' in l:
            d=dict(re.findall(r'(\w+)=(\S+)',l)); n=sum(int(a.split(':')[1]) for a in d.get('comp','').split(',') if a.split(':')[0] in TK)
            if n: L.append((int(d['f']),n,float(d['cx']),float(d['cz'])))
    return L
def one(a):
    q=a.split('='); n,p=q[0],q[1]; O=orders(q[2]) if len(q)>2 else []; s=T(p); H=s.track(5,13); out=[]; X=[]
    if not H: return n,[],[]
    main=max(H,key=lambda k:sum(len(g) for _,g in H[k]['seq'])); N={k:chr(65+i) if i<26 else 'z%d'%i for i,k in enumerate(sorted(H,key=lambda k:H[k]['born']))}; at={k:dict(H[k]['seq']) for k in H}
    own=lambda f,g,i:any(abs(o[0]-f)<=225 and math.hypot(o[2]-i['x'],o[3]-i['z'])<=900 and .4<=o[1]/len(g)<=2.5 for o in O)
    for k in N:
        h=H[k]; F=[f for f,_ in h['seq']]; st=[s.state(f,g) for f,g in h['seq'][::5]]; mine=np.mean([own(f,g,i) for (f,g),i in zip(h['seq'][::5],st)]) if O else -1
        kt=ke=lost=0
        for (f,g),nx in zip(h['seq'],h['seq'][1:]):
            P=[s.U[f][0][u][1:] for u in g if u in s.U[f][0]]; hit=lambda x,z:any(math.hypot(x-a_,z-b_)<=700 for a_,b_ in P); f1=nx[0]
            for u,v in s.U[f][1].items():
                if u not in s.U[f1][1] and hit(v[1],v[2]) and v[0]!='corfav': kt+=R.cost(v[0])
            lost+=sum(R.cost(s.U[f][0][u][0]) for u in g if u in s.U[f][0] and u not in s.U[f1][0])
            ke+=sum(b[6] for b in s.B.values() if b[2]==1 and f<b[1]<=f1 and hit(b[4],b[5]))
        src=h['src']; b=before=left=None; f0=F[0]
        if src in N:
            p0=[f for f in at[src] if f<=f0-90]; p1=[f for f in at[src] if f>=f0]
            if p0: b=s.state(p0[-1],at[src][p0[-1]]); before=(b['w'],b['foe'])
            if p1: c=s.state(p1[0],at[src][p1[0]]); left=(c['w'],c['foe'])
        out.append(dict(game=n,id=N[k],main=k==main,t0=f0,t1=F[-1],src=N.get(src),into=N.get(h.get('into'),h.get('into','end')),n=st[0]['n'],w=st[0]['w'],foe0=st[0]['foe'],foemax=max(i['foe'] for i in st),wmax=max(i['w'] for i in st),deep=max(i['deep'] for i in st),before=before,left=left,kt=kt,ke=ke,lost=lost,mine=mine,kind=st[0]['kind'].most_common(2),wend=st[-1]['w'],fend=st[-1]['foe']))
    seen={}
    for f in s.F:
        for k in at:
            for u in at[k].get(f,()): seen.setdefault(u,(f,k))
    for u,(f,k) in seen.items():
        old=[g for g in [at[k][f]] ][0]
        two=sum(f in at[j] for j in at)
        if f>H[k]['born']+450 and two>=2: X.append((k==main,f-s.born[u],R.cost(s.U[f][0][u][0]) if u in s.U[f][0] else 0))
    return n,out,X
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(6) as ex: Z=list(ex.map(one,[a for a in sys.argv[1:] if a[0]!='-']))
    k=lambda v:'-' if v is None else '%.1f v %.1f'%(v[0]/1000,v[1]/1000)
    for n,o,X in Z:
        print(n,'fronts',len(o),'| new tanks while 2+ fronts: %d, to the biggest one %.0f%%'%(len(X),100*np.mean([x[0] for x in X] or [0])))
        for r in o:
            if '-v' in sys.argv or n=='mir2': print('  %s%s %s-%s from %s -> %s | %d tanks %.1fk (%s) | mother before %s, left with %s | met %.1fk at first, drew up to %.1fk | deepest %.0f%% | killed %d tanks-metal + %d buildings, lost %d | user %.0f%%'%(r['id'],'*' if r['main'] else ' ',tm(r['t0']),tm(r['t1']),r['src'] or 'new',r['into'],r['n'],r['w']/1000,','.join(a for a,_ in r['kind']),k(r['before']),k(r['left']),r['foe0']/1000,r['foemax']/1000,r['deep'],r['kt'],r['ke'],r['lost'],100*r['mine']))
    if '--own' in sys.argv:
        for w,c in(('SPLIT',lambda r:r['before'] and r['left']),('JOIN',lambda r:r['into'] not in('dead','end'))):
            for n,o,_ in Z:
                for r in o:
                    if r['mine']>=.3 and not r['main'] and c(r): print(w,n,r['id'],tm(r['t0'] if w=='SPLIT' else r['t1']),('from %s: before %s, share %.0f%%, left %s, met %.1fk, deepest %.0f%%'%(r['src'],k(r['before']),100*r['w']/r['before'][0],k(r['left']),r['foe0']/1000,r['deep'])) if w=='SPLIT' else 'into %s: started %.1fk, joined with %s after %.0f s'%(r['into'],r['w']/1000,k((r['wend'],r['fend'])),(r['t1']-r['t0'])/30))
    for t,sel in(('user, their own order',lambda r:r['game'][0]!='g' and r['mine']>=.3),('user games, v5 ran it',lambda r:r['game'][0]!='g' and 0<=r['mine']<.3),('our bot',lambda r:r['game'][0]=='g')):
        L=[r for _,o,_ in Z for r in o if sel(r) and not r['main']]; P=[r for r in L if r['before'] and r['left']]; md=lambda v:np.median(v) if len(v) else float('nan'); rt=lambda q:min(9,q[0]/max(300,q[1]))
        print(t,': side fronts',len(L),'| split off a group',len(P),'| mother: ratio before %.1f, after %.1f, share sent %.0f%%'%(md([rt(r['before']) for r in P]),md([rt(r['left']) for r in P]),100*md([r['w']/max(1,r['before'][0]) for r in P])),'| size %.1fk, drew %.1fx its strength'%(md([r['w'] for r in L])/1000,md([r['foemax']/max(1,r['wmax']) for r in L])),'| lasts %.0f s'%md([(r['t1']-r['t0'])/30 for r in L]),'| killed per metal lost %.1f (tanks %.0f, buildings %.0f, lost %.0f)'%(sum(r['kt']+r['ke'] for r in L)/max(1,sum(r['lost'] for r in L)),*[np.mean([r[c] for r in L] or [0]) for c in('kt','ke','lost')]),'| ends: dead %.0f%%, joins another %.0f%%'%(100*np.mean([r['into']=='dead' for r in L] or [0]),100*np.mean([r['into'] not in('dead','end') for r in L] or [0])),'| ratio when it joined %.1f'%md([min(9,r['wend']/max(300,r['fend'])) for r in L if r['into'] not in('dead','end')]))
