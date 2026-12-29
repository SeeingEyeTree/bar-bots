"""Does the front map get truer when it also asks where a raid may be that we do not see?  (#341)  Every 30 s, 5:30-11:30: the seconds a raid needs to our ring by the front map: from everything (the truth), from what we know, and from that + the hidden.
wrong = the map is 10 s or more off the truth.    python .../trust_front.py <folder> [chance]"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from trust import *
import hold as H
def fr(a):
    import lupa.luajit21 as LU
    p,s,CH=a; name=os.path.relpath(os.path.dirname(p),K.FOG); U,B=R.load(p); S,L=see(p,s); lua=LU.LuaRuntime(); GM=lua.execute('return dofile("bar_framework/ground_math.lua")'); G=GM.Grid(12288,12288); tb=lua.table_from; T_=lambda v:tb([tb(q) for q in v]); nop=lua.eval('function() end')
    D=lua.execute('return dofile("bar_framework/ground_doubt.lua")').New(tb(dict(GM=GM,G=G))); mk=lua.eval('function(s) return function(x, z) local k = math.min(47, math.floor(z / 256)) * 48 + math.min(47, math.floor(x / 256)) + 1; return s:byte(k) == 49 end end')
    hid=lua.eval('function(GM, G, D, ch) return function(w) local o = {}; for c = 1, G.n do if D.Chance(D.hidden[c], w) >= ch then local x, z = GM.Centre(G, c); o[#o + 1] = { x, z } end end return o end end')
    bs=[np.median([(q[4],q[5]) for q in B.values() if q[2]==t and q[0]<9000],0) for t in(0,1)]; F=[f for f in sorted(U) if 7200<=f<=20700]
    def ask(c,f,U,B_,lu): return f,[(int(u),t.sx,t.sz,t.vx,t.vz,t.x,t.z,t.age or 0,t.k.name,bool(t.seen)) for u,t in c.tracks.items() if t.k and t.k.ground]
    got=dict(K.play(name,s,{},ask={f:ask for f in F})); out=[]; hz=float(H.M('corgator'))
    for f in F:
        if f not in got: continue
        tr=[t for t in got[f] if Q.tank(t[8])]; bl=[q for q in B.values() if q[0]<=f<q[1]]; lab=[(float(q[4]),float(q[5])) for q in bl if q[2]==1-s and q[3] in LAB]; l,r=L[f if f in L else min(L,key=lambda q:abs(q-f))]; ms=lambda n:float(K.ms(n))
        D.Step(f,T_([(t[0],t[1],t[2],t[3],t[4],float(Q.sp(t[8])),ms(t[8])) for t in tr if not t[9] and t[7]>1.5]),sum(ms(t[8]) for t in tr),T_(lab),mk(''.join('1' if q else '0' for q in (l|r).ravel()).encode()),float(bs[s][0]),float(bs[s][1]))
        if f%900 or f<9900: continue
        tk=lambda n,x,z:(float(x),float(z),ms(n),float(H.M(n)),float(Q.sp(n)),n in Q.ASSAULT); own=T_([tk(v[0],v[1],v[2]) for v in U[f][s].values() if Q.tank(v[0])]); eco=T_([(float(q[4]),float(q[5])) for q in bl if q[2]==s])
        o=[]
        for i,mv in enumerate(([tk(v[0],v[1],v[2]) for v in U[f][1-s].values() if Q.tank(v[0])],[tk(t[8],t[5],t[6]) for t in tr],None)):
            if mv is not None: keep=mv
            pic=tb(dict(mv=T_(keep),labs=T_(lab))); 
            if i==2: pic.Hid=hid(GM,G,D,CH)
            X=GM.Front(G,pic,own,eco,nop); ls=[l.t for l in X.leaks.values()]; o.append(min(ls) if ls else 120)
        out.append(o)
    return p,s,out
if __name__=='__main__':
    for ch in([float(sys.argv[2])] if len(sys.argv)>2 else (.2,.35,.5)):
        with ProcessPoolExecutor(7) as ex: Z=np.array([r for p,s,o in ex.map(fr,[(p,s,ch) for p in games(sys.argv[1])[1::2] for s in(0,1)]) for r in o],float)
        d=Z[:,1:]-Z[:,:1]; print('chance %.2f n %d'%(ch,len(Z)),' | '.join('%s: safe though it is not %2.0f%%, alarm though it is safe %2.0f%%, within 10 s %2.0f%%, middle error %.0f s'%(n,100*(d[:,i]>=10).mean(),100*(d[:,i]<=-10).mean(),100*(abs(d[:,i])<10).mean(),np.median(abs(d[:,i]))) for i,n in enumerate(('what we know','+ hidden'))),flush=True)
