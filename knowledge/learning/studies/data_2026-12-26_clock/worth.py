"""What is a place worth?  (study 2026-12-26_what_a_place_is_worth.md)   python .../worth.py <trips.json> ...   (paths.py --out makes them)
Among cells open to the group and within 700 of known buildings: the rank (0 best, 1 worst) of where the raid went in its first 20 s, by four orders; and what raids kill a second a metal of theirs"""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, paths as Q
def prices():
    import lupa.luajit21 as L
    lua=L.LuaRuntime(); return dict(lua.execute(r'''local D=dofile("ecosim/unitdefs.lua"); UnitDefs={}; for _,d in pairs(D.units) do UnitDefs[d.id]=d end
      local V=dofile("bar_framework/value_weights.lua"); local o={}; for id,d in pairs(UnitDefs) do o[d.name]=V.Value(id) end; return o''').items()),dict(lua.execute('local o={}; local V=dofile("bar_framework/value_weights.lua"); for id,d in pairs(UnitDefs) do o[d.name]=V.Category(id) end; return o').items())
VW,CAT=prices(); RATE=.05
isecon=lambda n:CAT.get(n) in('eco','bp')
def worth(pic,r=700):
    V=np.zeros((Q.N,Q.N))
    for x,z,n in pic['bld']+pic['con']: V+=VW.get(n,100)*(np.hypot(Q.CX-x,Q.CZ-z)<=r)
    for x,z in pic['com']: V[np.hypot(Q.CX-x,Q.CZ-z)<=750]=0
    return V
def score(V,arr,stay,m,rate=RATE):
    k=max(.1,rate*m); return np.where(stay>=3,np.minimum(V,k*stay),0)/(np.where(np.isfinite(arr),arr,1e9)+np.minimum(60,V/k)+10)
def rank(S,ok,g):
    a,b=g; near=np.zeros_like(ok); near[max(0,a-1):a+2,max(0,b-1):b+2]=True
    if not (near&ok).any() or ok.sum()<8: return None
    return float((S[ok]>S[near&ok].max()).mean())
if __name__=='__main__':
    for p in sys.argv[1:]:
        T=json.load(open(p)); out=[]; rt=[]
        for r in T:
            if not r['pic']['bld']: continue
            pic=r['pic']; F=Q.shut_map(pic,r['w'],dict(Q.P0,PUSH=1300.)); arr,_=Q.reach(F,r['x'],r['z'],r['speed']); stay=np.where(np.isfinite(arr),np.minimum(60,F-np.where(np.isfinite(arr),arr,0)),0)
            V=worth(pic); E=np.zeros_like(V)
            for x,z,v in pic['eco']: E+=v*(np.hypot(Q.CX-x,Q.CZ-z)<=700)
            w=[(x,z) for h,x,z,n in r['way'] if r['f0']<=h<=r['f0']+600]; g=Q.ij(float(np.median([a for a,_ in w])),float(np.median([b for _,b in w]))) if w else Q.ij(r['x'],r['z']); ok=(stay>=3)&(V>0); m=r['m']
            q=[rank(S,ok,g) for S in(score(V,arr,stay,m),score(E,arr,stay,m,.025),V,-np.where(np.isfinite(arr),arr,1e9))]; t=(r['way'][-1][0]-r['f0'])/30 if r['way'] else 0
            out.append((r['name'][0]+str(r['side']),q,ok[g])); 
            if t>=9 and r['kv']>0: rt.append(r['kv']/t/m)
        print(os.path.basename(os.path.dirname(p)),'raids that hit: metal killed a second a metal of raiders, middle %.3f, best tenth %.3f'%(np.median(rt),np.percentile(rt,90)))
        for who,nm in(('u0','the user'),('v0','v5 side 0'),('u1','their opponents'),('v1','opponents of v5'),('n0','new games side 0'),('n1','new games side 1')):
            a=[q for k,q,_ in out if k==who and q[0] is not None]; n=sum(k==who for k,_,_ in out)
            if n: print('  %-18s raids %3d, went to open ground %3d (%d%%) | middle rank there: worth a second %.2f, eco price a second %.2f, most worth %.2f, nearest %.2f | in the best third %d%% %d%% %d%% %d%%'%((nm,n,len(a),100*len(a)/n)+tuple(np.median([q[i] for q in a]) for i in range(4))+tuple(100*np.mean([q[i]<=1/3 for q in a]) for i in range(4))) if a else '  %s %d raids, none on open ground'%(nm,n))
