"""Growth x Raid (#357): "raid the enemy growth and protect our own" (user 2026-12-27).   python .../go_guard.py <folder with fog*/> [widget|bot]
Every 30 s from 3:00, each side as the attacker, the game's own code (GM.Growth, GM.Raid), everything known: which of the places where the other side grows lose eco (stood 15 s) or constructors in the next 90 s?
Told by: the share of the growth there; how long the Raid map says a group of ours could be there; the two together (GM.Aims).    rank = 0.5 chance, 1 always.   Places by labs left out.
Expected (written before): together 0.70 or more, better than either alone; raid with the labs not counted better than with them; a minute with an open growing place loses growth more often than one without (0.6 or more)."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from value_where import *
import clock_run as K
SET={'widget':{},'bot':dict(BUDGET=1.2,PER_M=.77,BOTH_S=16,THERE_K=1.,NANO=0,FULL=0)}
def auc(v,y):
    v=np.asarray(v,float); y=np.asarray(y,bool); n,m=y.sum(),(~y).sum()
    if not n or not m: return np.nan
    o=np.argsort(v,kind='stable'); r=np.empty(len(v)); s=v[o]; i=0
    while i<len(v):
        j=i
        while j+1<len(v) and s[j+1]==s[i]: j+=1
        r[o[i:j+1]]=(i+j)/2+1; i=j+1
    return (r[y].sum()-n*(n+1)/2)/(n*m)
def one(a):
    p,mode,allrest=a
    import lupa.luajit21 as LU
    lua=LU.LuaRuntime(); GM=lua.execute('return dofile("bar_framework/ground_math.lua")'); lt=lua.table_from; T=lambda L:lt([lt(list(q)) for q in L]); G=GM.Grid(12288,12288); nop=lua.eval('function() end')
    for k,v in SET[mode].items(): GM.R[k]=v
    run=lua.eval('''function(GM, G, pic, own, allrest, nop)
        local dive, groups = {}, {}
        for _, u in ipairs(own) do if u[6] then dive[#dive + 1] = u end end
        for q, g in ipairs(GM.Groups(dive)) do local mine, o = {}, {}; for _, u in ipairs(g) do mine[u] = true end for _, u in ipairs(allrest and own or dive) do if not mine[u] then o[#o + 1] = u end end groups[q] = { units = g, rest = o } end
        local cells, g = GM.Raid(G, pic, groups, nop); local eta = {}
        for c = 1, G.n do local b = 999; for q = 1, #groups do local r = g[q]; local x, z = GM.Centre(G, c); b = math.min(b, math.sqrt((x - r.x) ^ 2 + (z - r.z) ^ 2) / r.v) end eta[c] = b end
        return cells, eta end''')
    U,B=R.load(p); fs=sorted(U); out=[]; tower=lambda n:K.ms(n)>0 and CAT.get(n) not in('eco','bp') and n not in R.LAB
    for f in range(5400,int(fs[-1])-2700,900):
        if f not in U or f+2700 not in U: continue
        S=[]; W_=[]; pics=[]; own=[]
        for s in(0,1):
            bl=[b for b in B.values() if b[2]==s and b[0]<=f<b[1]]; what=lambda n:'lab' if n in R.LAB else 'nano' if 'nanotc' in n else 'eco'
            L=[(b[4],b[5],val(b[3]),what(b[3])) for b in bl if CAT.get(b[3]) in('eco','bp') or b[3] in R.LAB]+[(v[1],v[2],val(v[0]),'con') for v in U[f][s].values() if v[0] in R.BLD and v[0] not in('cornecro','armrectr','cormlv','armmlv')]
            new=[(b[4],b[5],val(b[3])) for b in bl if CAT.get(b[3])=='eco' and b[0]>f-1800]; S.append(lt(dict(items=T(L),new=T(new),eco=sum(val(b[3]) for b in bl if CAT.get(b[3])=='eco'))))
            tk=[(float(v[1]),float(v[2]),float(K.ms(v[0])),float(H.M(v[0])),float(Q.sp(v[0])),bool(GM.ASSAULT[v[0]])) for v in U[f][s].values() if Q.tank(v[0]) and K.ms(v[0])>0]
            labs=[(b[4],b[5]) for b in bl if b[3] in R.LAB]; nano=[(b[4],b[5]) for b in bl if 'nanotc' in b[3] and any(math.hypot(b[4]-x,b[5]-z)<600 for x,z in labs)]
            own.append(tk); pics.append(dict(mv=T(tk),tw=T([(b[4],b[5],float(K.ms(b[3])),float(H.M(b[3])),600.) for b in bl if tower(b[3])]),nano=T(nano),inc=sum(2.4 if b[3]=='cormex' else 9.6 if b[3]=='cormoho' else 0 for b in bl)))
        for s in(0,1):
            e=1-s
            if sum(1 for q in S[e]['items'].values() if q[4]=='eco')<15 or not any(t[5] for t in own[s]): continue
            g=GM.Growth(G,S[s],S[e],nop); ra,et=run(GM,G,lt(pics[e]),T(own[s]),allrest,nop); c0=lambda c:((c-1)//N,(c-1)%N)
            D_=[]                                               # (dead with an attacker's tank within 700: not what a side takes down itself)
            hit=lambda h,x,z:any((v[1]-x)**2+(v[2]-z)**2<490000 for k in(h-90,h) for v in U.get(k,({},{}))[s].values() if Q.tank(v[0]))
            for b in B.values():
                if b[2]==e and CAT.get(b[3])=='eco' and b[0]<=f and f<b[1]<=f+2700 and b[1]-b[0]>=450 and hit(int(b[1]//90*90),b[4],b[5]): D_.append((b[4],b[5],1))
            for u,v in U[f][e].items():
                if v[0] in R.BLD and u not in U[f+2700][e]:
                    h=f
                    while u in U.get(h+90,({},{}))[e]: h+=90
                    q=U[h][e][u]
                    if hit(h,q[1],q[2]): D_.append((v[1],v[2],1))
            dead=cells(D_)
            gr=[(g.cells[c].on.b,ra[c],bool(g.cells[c].on.hardb),dead[c0(c)],et[c]) for c in range(1,N*N+1) if g.cells[c].on.b>0.004]
            if gr: out.append((f,s,gr,sum(t[2] for t in own[s])/max(1,sum(t[2] for t in own[e]))))
    return os.path.basename(os.path.dirname(p)),out
def show(Z,tag):
    r={k:[] for k in('growth','open','both','near','growth, near')}; big=[]; ys=[]; mr=[]; cov=[]
    for n,o in Z:
        for f,s,g,q in o:
            a=np.array([x for x in g if not x[2]],float).reshape(-1,5)
            if not len(a): continue
            op=np.minimum(1,a[:,1]/20.)*(a[:,1]>=8); both=a[:,0]*op; y=a[:,3]>0
            big.append(both.sum()); ys.append(y.any()); mr.append(q); cov.append((op>0).mean())
            if y.any() and not y.all(): [r[k].append(auc(v,y)) for k,v in(('growth',a[:,0]),('open',a[:,1]),('both',both+1e-6*a[:,1]),('near',-a[:,4]),('growth, near',a[:,0]/(a[:,4]+20)))]
    big,ys,mr=map(np.array,(big,ys,mr)); print('%-28s which place: growth %.2f, open %.2f, both %.2f, near %.2f, growth/way %.2f (%d moments) | whether any is hit (%d of %d): open growth %.2f, army ratio %.2f | hit %2.0f%% with 10%%+ of the growth open, %2.0f%% without | %2.0f%% of growing cells open'%(tag,*[np.nanmean(r[k]) for k in('growth','open','both','near','growth, near')],len(r['open']),ys.sum(),len(ys),auc(big,ys),auc(mr,ys),100*ys[big>=.1].mean(),100*ys[big<.1].mean(),100*np.mean(cov)))
if __name__=='__main__':
    P_=games(sys.argv[1]); m=sys.argv[2] if len(sys.argv)>2 else 'bot'; ar=len(sys.argv)>3
    with ProcessPoolExecutor(5) as ex: Z=list(ex.map(one,[(p,m,ar) for p in P_]))
    print(len(Z),'games, settings',m,'rest = all tanks' if ar else 'rest = assault units')
    show(Z,'all'); show([(n,[x for x in o if x[1]==0]) for n,o in Z if n[0]=='u'],'the user attacking'); show([(n,[x for x in o if x[1]==1]) for n,o in Z if n[0]=='u'],'against the user')
    import pickle; pickle.dump(Z,open('C:/Users/malco/AppData/Local/Temp/claude/s/532574022365/scratchpad/gg_%s%d.pkl'%(m,ar),'wb'))
