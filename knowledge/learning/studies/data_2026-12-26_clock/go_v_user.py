"""The paper run (#357): when the user's raids left, did they go where the Go map says?   python .../go_v_user.py
The user's recorded raids of 3+ assault units (trips3.json) and GM.Aims at the moment each left, everything known, no air.  went = a point of its way within 1,000 of a named place in the next 90 s; chance = the share of all their growing places that lie as near to the named ones."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from go_guard import *
import json, aims_check as AC
S_='C:/Users/malco/AppData/Local/Temp/claude/s/532574022365/scratchpad/'
def aims(U,B,f,GM,lua,G):
    lt=lua.table_from; T=lambda L:lt([lt(list(q)) for q in L]); S=[]; pics=[]; own=[]; tower=lambda n:K.ms(n)>0 and CAT.get(n) not in('eco','bp') and n not in R.LAB
    what=lambda n:'lab' if n in R.LAB else 'nano' if 'nanotc' in n else 'eco'
    for s in(0,1):
        bl=[b for b in B.values() if b[2]==s and b[0]<=f<b[1]]
        L=[(b[4],b[5],val(b[3]),what(b[3])) for b in bl if CAT.get(b[3]) in('eco','bp') or b[3] in R.LAB]+[(v[1],v[2],val(v[0]),'con') for v in U[f][s].values() if v[0] in R.BLD and v[0] not in('cornecro','armrectr','cormlv','armmlv')]
        S.append(lt(dict(items=T(L),new=T([(b[4],b[5],val(b[3])) for b in bl if CAT.get(b[3])=='eco' and b[0]>f-1800]),eco=sum(val(b[3]) for b in bl if CAT.get(b[3])=='eco'))))
        tk=[(float(v[1]),float(v[2]),float(K.ms(v[0])),float(H.M(v[0])),float(Q.sp(v[0])),bool(GM.ASSAULT[v[0]])) for v in U[f][s].values() if Q.tank(v[0]) and K.ms(v[0])>0]; own.append(T(tk)); pics.append(lt(dict(mv=T(tk),tw=T([(b[4],b[5],float(K.ms(b[3])),float(H.M(b[3])),600.) for b in bl if tower(b[3])]),nano=T([]),inc=0)))
    run=lua.eval('''function(GM, G, S1, S2, p1, p2, o1, o2) local nop = function() end
        local function Side(pic, own) local g = GM.Parties(own, GM.AIM.N); local _, r = GM.Raid(G, pic, g, nop); return { groups = g, res = r } end
        local gr = GM.Growth(G, S1, S2, nop); return gr, GM.Aims(G, gr, Side(p2, o1), Side(p1, o2), nop) end''')
    return run(GM,G,S[0],S[1],pics[0],pics[1],own[0],own[1])
def game(a):
    n,rows=a
    import lupa.luajit21 as LU
    lua=LU.LuaRuntime(); GM=lua.execute('return dofile("bar_framework/ground_math.lua")'); G=GM.Grid(12288,12288); o=[]
    for k,v in SET['bot'].items(): GM.R[k]=v
    U,B=R.load(S_+'fog2/'+n+'/infolog.txt')
    for r in rows:
        f=r['f']; f=min(U,key=lambda q:abs(q-f)); gr,A=aims(U,B,f,GM,lua,G); go=[(q.x,q.z,q.v,q.eta) for q in A.go.values()]
        w=[(x,z) for h,x,z,_ in r['way'] if f<=h<=f+2700]; near=lambda L,x,z:min((math.hypot(x-a,z-b) for a,b in L),default=9e9)
        gc=[(((c-1)//N+.5)*384,((c-1)%N+.5)*384) for c in range(1,N*N+1) if gr.cells[c].on.b>.004 and not gr.cells[c].on.hardb]; at=[(q[0],q[1]) for q in go]
        o.append((n,f,r['n'],[near(w,x,z)<=1000 for x,z in at],[np.mean([near(at[:m],x,z)<=1000 for x,z in gc]) if gc and at else 0 for m in(1,3)],go[0][2:] if go else None,A.openB,r['kv']/max(1,r['m']),r['lost']))
    return o
if __name__=='__main__':
    by={}
    for r in json.load(open(S_+'fog2/trips3.json')):
        if r['name'][0]=='u' and r['side']==0 and sum(v for k,v in r['comp'].items() if k in('corgator','corraid','correap'))>=3: by.setdefault(r['name'],[]).append(r)
    with ProcessPoolExecutor(5) as ex: Z=[r for z in ex.map(game,by.items()) for r in z]
    has=[r for r in Z if r[5]]; print(len(Z),'raids of the user, a place named for',len(has)); 
    print('went to the first place %.0f%% (chance %.0f%%), to one of the three %.0f%% (chance %.0f%%)'%(100*np.mean([r[3][0] for r in has]),100*np.mean([r[4][0] for r in has]),100*np.mean([any(r[3]) for r in has]),100*np.mean([r[4][1] for r in has])))
    for t,q in(('went to one',[r for r in has if any(r[3])]),('went elsewhere',[r for r in has if not any(r[3])]),('nothing named',[r for r in Z if not r[5]])): print('  %-15s n %2d killed per metal %.2f (median), lost %.0f%%'%(t,len(q),np.median([r[7] for r in q]) if q else 0,100*np.mean([r[8] for r in q]) if q else 0))
    for r in sorted(Z): print('   %-9s %2d:%02d %2d units  %s  %s'%(r[0],r[1]//1800,r[1]//30%60,r[2],'went to '+str(r[3].index(True)+1) if any(r[3]) else 'elsewhere' if r[5] else 'nothing open','' if not r[5] else 'first: %.0f%% in %.0f s'%(100*r[5][0],r[5][1])))
