"""GM.Aims itself (#357), over the recordings, everything known, no air.   python .../aims_check.py <folder with fog*/>
WHEN: does an attack kill growth (go_guard.py's count: eco or constructors with an attacker's tank within 700) in the next 90 s, told by the share that is open.   WHERE: when it does, are the kills within a cell of the 1 / 3 places the map names, against the share of all growing cells those cover (= chance)."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import go_guard as GO
from go_guard import *
def one(p):
    import lupa.luajit21 as LU
    lua=LU.LuaRuntime(); GM=lua.execute('return dofile("bar_framework/ground_math.lua")'); lt=lua.table_from; T=lambda L:lt([lt(list(q)) for q in L]); G=GM.Grid(12288,12288)
    for k,v in SET['bot'].items(): GM.R[k]=v
    run=lua.eval('''function(GM, G, S1, S2, p1, p2, o1, o2) local nop = function() end
        local function Side(pic, own) local g = GM.Parties(own, GM.AIM.N); local _, r = GM.Raid(G, pic, g, nop); return { groups = g, res = r } end
        local gr = GM.Growth(G, S1, S2, nop); return gr, GM.Aims(G, gr, Side(p2, o1), Side(p1, o2), nop) end''')
    U,B=R.load(p); fs=sorted(U); out=[]; tower=lambda n:K.ms(n)>0 and CAT.get(n) not in('eco','bp') and n not in R.LAB; c0=lambda c:((c-1)//N,(c-1)%N)
    for f in range(5400,int(fs[-1])-2700,900):
        if f not in U or f+2700 not in U: continue
        S=[]; pics=[]; own=[]; ne=[]
        for s in(0,1):
            bl=[b for b in B.values() if b[2]==s and b[0]<=f<b[1]]; what=lambda n:'lab' if n in R.LAB else 'nano' if 'nanotc' in n else 'eco'
            L=[(b[4],b[5],val(b[3]),what(b[3])) for b in bl if CAT.get(b[3]) in('eco','bp') or b[3] in R.LAB]+[(v[1],v[2],val(v[0]),'con') for v in U[f][s].values() if v[0] in R.BLD and v[0] not in('cornecro','armrectr','cormlv','armmlv')]
            S.append(lt(dict(items=T(L),new=T([(b[4],b[5],val(b[3])) for b in bl if CAT.get(b[3])=='eco' and b[0]>f-1800]),eco=sum(val(b[3]) for b in bl if CAT.get(b[3])=='eco')))); ne.append(sum(q[3]=='eco' for q in L))
            tk=[(float(v[1]),float(v[2]),float(K.ms(v[0])),float(H.M(v[0])),float(Q.sp(v[0])),bool(GM.ASSAULT[v[0]])) for v in U[f][s].values() if Q.tank(v[0]) and K.ms(v[0])>0]; own.append(tk)
            labs=[(b[4],b[5]) for b in bl if b[3] in R.LAB]; pics.append(lt(dict(mv=T(tk),tw=T([(b[4],b[5],float(K.ms(b[3])),float(H.M(b[3])),600.) for b in bl if tower(b[3])]),nano=T([]),inc=0)))
        if min(ne)<15: continue
        t0=time.perf_counter(); gr,A=run(GM,G,S[0],S[1],pics[0],pics[1],T(own[0]),T(own[1])); ms=1e3*(time.perf_counter()-t0)
        for s in(0,1):
            e=1-s; k='b' if s==0 else 'a'; hit=lambda h,x,z:any((v[1]-x)**2+(v[2]-z)**2<490000 for q in(h-90,h) for v in U.get(q,({},{}))[s].values() if Q.tank(v[0])); D_=[]
            for b in B.values():
                if b[2]==e and CAT.get(b[3])=='eco' and b[0]<=f and f<b[1]<=f+2700 and b[1]-b[0]>=450 and hit(int(b[1]//90*90),b[4],b[5]): D_.append((b[4],b[5],1))
            for u,v in U[f][e].items():
                if v[0] in R.BLD and u not in U[f+2700][e]:
                    h=f
                    while u in U.get(h+90,({},{}))[e]: h+=90
                    if hit(h,*U[h][e][u][1:3]): D_.append((v[1],v[2],1))
            dead=cells(D_); grow=np.zeros((N,N))
            for c in range(1,N*N+1):
                o=gr.cells[c].on
                if o[k]>.004 and not o['hard'+k]: grow[c0(c)]=o[k]
            sp=[c0(q.cell) for q in (A.go if s==0 else A.guard).values()]; y=dead*(grow>0); r=[]
            for n in(1,3):
                m=np.zeros((N,N),bool)
                for i,j in sp[:n]: m[max(0,i-2):i+3,max(0,j-2):j+3]=True
                r+=[y[m].sum()/y.sum() if y.sum() else np.nan,(m&(grow>0)).sum()/max(1,(grow>0).sum()),float((y*m).sum()>0)]
            out.append((s,A.openB if s==0 else A.openA,y.sum()>0,len(sp),*r,ms,sum(t[2] for t in own[s])/max(1,sum(t[2] for t in own[e]))))
    return os.path.basename(os.path.dirname(p)),out
import time
def show(Z,tag,sel):
    a=np.array([r for n,o in Z for r in o if sel(n,r[0])],float); y=a[:,2]>0; g=y&(a[:,3]>0); b=a[:,1]>=.1
    print('%-20s %4d moments, %3d hit | WHEN %.2f (army ratio %.2f): 10%%+ open %d moments, hit %2.0f%%; less %2.0f%%; none open %2.0f%% | WHERE (%d): kills within the first place %2.0f%% (chance %2.0f%%), the three %2.0f%% (chance %2.0f%%), any kill there %2.0f%%'%(tag,len(a),y.sum(),auc(a[:,1],y),auc(a[:,11],y),b.sum(),100*y[b].mean(),100*y[~b].mean(),100*y[a[:,1]<=0].mean() if (a[:,1]<=0).any() else np.nan,g.sum(),*(100*np.nanmean(a[g,i]) for i in(4,5,7,8,9))))
    return a
if __name__=='__main__':
    with ProcessPoolExecutor(5) as ex: Z=list(ex.map(one,games(sys.argv[1])))
    a=show(Z,'all',lambda n,s:1); show(Z,'as "go"',lambda n,s:s==0); show(Z,'as "guard"',lambda n,s:s==1); show(Z,'the user attacks',lambda n,s:n[0]=='u' and s==0); show(Z,'against the user',lambda n,s:n[0]=='u' and s==1)
    print('ms a moment: middle %.0f, worst %.0f'%(np.median(a[:,10]),a[:,10].max()))
