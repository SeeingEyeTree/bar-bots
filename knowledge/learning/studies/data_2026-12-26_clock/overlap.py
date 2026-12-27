"""Do the maps say the same things? (#358, user 2026-12-27: "is there any overlap?")   python .../overlap.py <folder with fog*/>
Every 30 s, both sides, everything known, no air, the maps' own code.
FRONT v GUARD   which tells that growth (or any eco) of the defender is hit in the next 90 s;  does Front add anything once GUARD is known
RAID v GO       how often Raid's first place / one of its three is one of GO's (within 1,000)
CONTROL v RAID  the share of the map on which "ours by Control" = "open by Raid";  the same on the ground within 1,500 of their eco
STANDS v GROWTH rank correlation over the cells of a side
Expected (written before): GUARD tells as well as Front or better; Raid's first place is a GO place in half or more; Control and Raid agree on 60-80%: not the same map."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from go_guard import *
from go_v_user import SET
def one(p):
    import lupa.luajit21 as LU
    lua=LU.LuaRuntime(); GM=lua.execute('return dofile("bar_framework/ground_math.lua")'); G=GM.Grid(12288,12288); lt=lua.table_from; T=lambda L:lt([lt(list(q)) for q in L])
    for k,v in SET['bot'].items(): GM.R[k]=v
    run=lua.eval('''function(GM, G, S1, S2, p1, p2, o1, o2, b2, c2, e2) local nop = function() end
        local function Side(pic, own) local g = GM.Parties(own, GM.AIM.N); local cells, r = GM.Raid(G, pic, g, nop); return { groups = g, res = r, cells = cells } end
        local us, them = Side(p2, o1), Side(p1, o2)
        local gr = GM.Growth(G, S1, S2, nop); local A = GM.Aims(G, gr, us, them, nop)
        local F = GM.Front(G, p1, o2, e2, nop)                    -- the defender's front (side 2) against side 1
        local soon; for _, l in pairs(F.leaks) do if not soon or l.t < soon then soon = l.t end end
        GM.Edges(b2, nop); local all = {}
        for q, g in ipairs(us.groups) do for i, c in ipairs(GM.Places(G, us.res[q], g.m, b2, c2, nop)) do if i <= 3 then all[#all + 1] = c end end end
        table.sort(all, function(p, q) if p.s ~= q.s then return p.s > q.s end return p.key < q.key end)
        return gr, A, soon, all, us.cells, GM.Control(G, p2, o1, {}, nop), GM.Value(G, S1, S2, nil, nop) end''')
    U,B=R.load(p); fs=sorted(U); out=[]; tower=lambda n:K.ms(n)>0 and CAT.get(n) not in('eco','bp') and n not in R.LAB; c0=lambda c:((c-1)//N,(c-1)%N)
    what=lambda n:'lab' if n in R.LAB else 'nano' if 'nanotc' in n else 'eco'
    for f in range(5400,int(fs[-1])-2700,900):
        if f not in U or f+2700 not in U: continue
        X=[]
        for s in(0,1):
            bl=[b for b in B.values() if b[2]==s and b[0]<=f<b[1]]; eco=[b for b in bl if CAT.get(b[3])=='eco']; labs=[(b[4],b[5]) for b in bl if b[3] in R.LAB]
            con=[(v[1],v[2],val(v[0])) for v in U[f][s].values() if v[0] in R.BLD and v[0] not in('cornecro','armrectr','cormlv','armmlv')]
            L=[(b[4],b[5],val(b[3]),what(b[3])) for b in bl if CAT.get(b[3]) in('eco','bp') or b[3] in R.LAB]; inc=sum(2.4 if b[3]=='cormex' else 9.6 if b[3]=='cormoho' else 0 for b in bl)
            tk=[(float(v[1]),float(v[2]),float(K.ms(v[0])),float(H.M(v[0])),float(Q.sp(v[0])),bool(GM.ASSAULT[v[0]])) for v in U[f][s].values() if Q.tank(v[0]) and K.ms(v[0])>0]
            X.append(dict(n=len(eco),tk=tk,eco=eco,S=lt(dict(items=T(L+[(a,b,c,'con') for a,b,c in con]),new=T([(b[4],b[5],val(b[3])) for b in eco if b[0]>f-1800]),eco=sum(val(b[3]) for b in eco),total=sum(q[2] for q in L)+sum(c for *_,c in con)+sum(t[3] for t in tk),inc=inc,tanks=T([(t[0],t[1],t[3]) for t in tk]))),
                pic=lambda tk=tk,bl=bl,labs=labs:lt(dict(mv=T(tk),tw=T([(b[4],b[5],float(K.ms(b[3])),float(H.M(b[3])),600.) for b in bl if tower(b[3])]),nano=T([]),labs=T(labs),inc=0)),
                b=[(b[4],b[5],val(b[3]),any(math.hypot(b[4]-x,b[5]-z)<700 for x,z in labs)) for b in bl if CAT.get(b[3]) in('eco','bp')],con=con))
        if min(x['n'] for x in X)<15: continue
        for s in(0,1):                                            # s attacks, e defends
            e=1-s; gr,A,soon,pl,rc,ct,V=run(GM,G,X[s]['S'],X[e]['S'],X[s]['pic'](),X[e]['pic'](),T(X[s]['tk']),T(X[e]['tk']),T(X[e]['b']),T(X[e]['con']),T([(b[4],b[5]) for b in X[e]['eco']]))
            hit=lambda h,x,z:any((v[1]-x)**2+(v[2]-z)**2<490000 for q in(h-90,h) for v in U.get(q,({},{}))[s].values() if Q.tank(v[0])); D_=[(b[4],b[5],1) for b in X[e]['eco'] if f<b[1]<=f+2700 and b[1]-b[0]>=450 and hit(int(b[1]//90*90),b[4],b[5])]
            soft=np.zeros((N,N),bool); g=np.zeros(N*N); w=np.zeros(N*N); r_=np.zeros(N*N); c_=np.zeros(N*N)
            for c in range(1,N*N+1):
                o=gr.cells[c].on; g[c-1]=o.b; soft[c0(c)]=o.b>.004 and not o.hardb; w[c-1]=V.cells[c].on.b; r_[c-1]=rc[c]>=8; c_[c-1]=ct[c].left>0
            dead=cells(D_); near=box(cells([(b[4],b[5],1) for b in X[e]['eco']]),4).ravel()>0; go=[(q.x,q.z) for q in A.go.values()]; ps=[(q.x,q.z) for q in pl.values()][:3]; d=[any(math.hypot(x-a,z-b)<=1000 for a,b in go) for x,z in ps]
            m=(g>0)|(w>0); rk=lambda v:np.argsort(np.argsort(v)); cor=np.corrcoef(rk(g[m]),rk(w[m]))[0,1] if m.sum()>5 else np.nan
            out.append((s,A.openB,soon or 0,(dead*soft).sum()>0,len(D_)>0,bool(ps) and bool(go),d[0] if d else 0,any(d),(r_==c_).mean(),(r_==c_)[near].mean(),cor,sum(t[2] for t in X[s]['tk'])/max(1,sum(t[2] for t in X[e]['tk'])),bool(ps),bool(go)))
    return out
if __name__=='__main__':
    with ProcessPoolExecutor(5) as ex: a=np.array([r for z in ex.map(one,games(sys.argv[1])) for r in z],float)
    print(len(a),'moments'); fr=np.where(a[:,2]>0,1000-a[:,2],0)
    for n,i in(('growth hit',3),('any eco hit',4)):
        y=a[:,i]>0; print('%-12s %d | told by GUARD %.2f, by Front (soonest leak) %.2f, Front shut or not %.2f, army ratio %.2f'%(n,y.sum(),auc(a[:,1],y),auc(fr,y),auc(a[:,2]>0,y),auc(a[:,11],y)))
        for t,m in(('10%+ open',a[:,1]>=.1),('less open',a[:,1]<.1)): print('      %-10s hit: Front leaks %2.0f%% (%d), Front shut %2.0f%% (%d)'%(t,100*y[m&(a[:,2]>0)].mean(),(m&(a[:,2]>0)).sum(),100*y[m&(a[:,2]<=0)].mean(),(m&(a[:,2]<=0)).sum()))
    b=a[a[:,5]>0]; print('Raid names a place at %.0f%% of moments, GO at %.0f%%; both %d: Raid\'s first is a GO place %.0f%%, one of three %.0f%%'%(100*a[:,12].mean(),100*a[:,13].mean(),len(b),100*b[:,6].mean(),100*b[:,7].mean()))
    print('Control ours = Raid open: %.0f%% of the map, %.0f%% near their eco | worth of what stands v growth, rank correlation %.2f'%(100*a[:,8].mean(),100*np.nanmean(a[:,9]),np.nanmean(a[:,10])))
