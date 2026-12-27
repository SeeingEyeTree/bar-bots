"""The game's own GM.Value (bar_framework/ground_math.lua) on the fights of value_where.py B: the rank of the place among the ground both could contest.   python .../value_lua.py <folder with fog*/>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from value_where import *
def one(p):
    import lupa.luajit21 as LU
    lua=LU.LuaRuntime(); GM=lua.execute('return dofile("bar_framework/ground_math.lua")'); lt=lua.table_from; T=lambda L:lt([lt(list(q)) for q in L]); G=GM.Grid(12288,12288); nop=lua.eval('function() end'); U,B=R.load(p); fs=sorted(U); W={}; o=[]
    for l in open(p,errors='replace'):
        i=l.find('[PW]')
        if i>=0: q=l[i+5:].split(' ',1); W[int(q[0])]=[tuple(map(int,c.split(':'))) for c in (q[1].strip().split(';') if len(q)>1 else []) if c]
    what=lambda n:'lab' if n in R.LAB else 'nano' if 'nanotc' in n else 'eco'
    for f in fs:
        if f<9000 or f%450 or f+2520 not in U: continue
        t=[{u:v for u,v in U[f][s].items() if Q.tank(v[0])} for s in(0,1)]; l=[{u:v for u,v in U[f+630][s].items() if Q.tank(v[0])} for s in(0,1)]
        if not all(t) or not all(l): continue
        now=HN.meet(*t); new=[c for c in HN.meet(*l) if all(math.hypot(c[0]-a,c[1]-b)>1500 for a,b in now)]
        if not new: continue
        A=[H.arrive([(v[1],v[2],H.M(v[0]),Q.sp(v[0])) for v in q.values()],CX.ravel(),CZ.ravel(),H.H0)[4].reshape(N,N) for q in t]; ok=(np.abs(np.log((A[0]+300)/(A[1]+300)))<math.log(1.5))&(A[0]>=300)&(A[1]>=300); S=[]
        for s in(0,1):
            bl=[b for b in B.values() if b[2]==s and b[0]<=f<b[1]]; L=[(b[4],b[5],val(b[3]),what(b[3])) for b in bl if CAT.get(b[3]) in('eco','bp')]+[(v[1],v[2],25000 if v[0]=='corcom' else val(v[0]),'com' if v[0]=='corcom' else 'con') for v in U[f][s].values() if v[0] in R.BLD or v[0]=='corcom']
            S.append(lt(dict(items=T(L),total=sum(q[2] for q in L)+sum(val(v[0]) for v in U[f][s].values() if v[0] not in R.BLD and v[0]!='corcom'),inc=sum(2.4 if b[3]=='cormex' else 9.6 if b[3]=='cormoho' else 0 for b in bl),tanks=T([(v[1],v[2],H.M(v[0])) for v in t[s].values()]))))
        h=max([q for q in W if q<=f] or [0]); V=GM.Value(G,S[0],S[1],None if 'nowrecks' in sys.argv else T([(i*400+200,j*400+200,m) for i,j,m in W.get(h,[])]),nop); M_=np.array([V.cells[c].v for c in range(1,N*N+1)]).reshape(N,N)
        for x,z in new:
            i,j=min(N-1,int(x//C_)),min(N-1,int(z//C_))
            if ok.sum()<20 or not ok[max(0,i-1):i+2,max(0,j-1):j+2].any(): continue
            o.append(float((M_[ok]<M_[i,j]).mean()+.5*(M_[ok]==M_[i,j]).mean()))
    return os.path.basename(os.path.dirname(p)),o
if __name__=='__main__':
    with ProcessPoolExecutor(3) as ex: Z=list(ex.map(one,games(sys.argv[1])))
    for nm,sel in(('all',lambda n:1),('user games',lambda n:n[0]=='u')): a=np.array([v for n,o in Z if sel(n) for v in o]); print(nm,len(a),'middle rank %.2f, best third %.0f%%'%(np.median(a),100*(a>=2/3).mean()))
