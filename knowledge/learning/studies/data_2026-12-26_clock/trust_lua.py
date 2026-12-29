"""The bot's own ground_doubt.lua on the recordings: is it as true as the paper version (trust.py)?   python .../trust_lua.py <folder>"""
import sys,os,time; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from trust import *
def play2(a):
    import lupa.luajit21 as LU
    p,s=a; U,B=R.load(p); S,L=see(p,s); lua=LU.LuaRuntime(); GM=lua.execute('return dofile("bar_framework/ground_math.lua")'); G=GM.Grid(12288,12288); X=lua.table_from(dict(GM=GM,G=G)); D=lua.execute('return dofile("bar_framework/ground_doubt.lua")').New(X)
    mk=lua.eval('function(s) return function(x, z) local k = math.min(47, math.floor(z / 256)) * 48 + math.min(47, math.floor(x / 256)) + 1; return s:byte(k) == 49 end end'); tb=lua.table_from; T={}; sk=sorted(S); j=0; out=[]; bs=[np.median([(q[4],q[5]) for q in B.values() if q[2]==t and q[0]<9000],0) for t in(0,1)]; tm=[]; ng=[]
    for f in sorted(U):
        if f>21400: break
        while j<len(sk) and sk[j]<=f+15:
            for u,(n,x,z) in S[sk[j]].items():
                t=T.get(u)
                if n=='?' and not t or n!='?' and not Q.tank(n): continue
                if t and 0<sk[j]-t[0]<=120: dt=(sk[j]-t[0])/30; w=min(1,dt/3); vx,vz=t[3]+((x-t[1])/dt-t[3])*w,t[4]+((z-t[2])/dt-t[4])*w
                else: vx=vz=0.
                T[u]=[sk[j],x,z,vx,vz,t[5] if t else n]
            j+=1
        al={int(u):q for u,q in U[f][1-s].items() if Q.tank(q[0])}; l,r=L[f if f in L else min(L,key=lambda q:abs(q-f))]; ms=lambda u:float(K.ms(al[u][0]))
        lost=[u for u,t in T.items() if u in al and f-t[0]>45]; lab=[(float(q[4]),float(q[5])) for q in B.values() if q[2]==1-s and q[0]<=f<q[1] and q[3] in LAB]; kn=sum(ms(u) for u in al if u in T)
        t0=time.perf_counter(); D.Step(f,tb([tb([u,T[u][1],T[u][2],float(T[u][3]),float(T[u][4]),float(Q.sp(T[u][5])),ms(u)]) for u in lost]),kn,tb([tb(q) for q in lab]),mk(''.join('1' if q else '0' for q in (l|r).ravel()).encode()),float(bs[s][0]),float(bs[s][1])); tm.append(time.perf_counter()-t0); ng.append(len(D.groups))
        if f%450 or f<9000: continue
        E=np.array([D.hidden[c] for c in range(1,1025)]).reshape(N,N); tr=np.zeros((N,N))
        for u in al:
            if u not in T or f-T[u][0]>45: tr[min(N-1,int(al[u][1]//C)),min(N-1,int(al[u][2]//C))]+=ms(u)
        i=(slice(2,-2),)*2; out.append(np.stack([disc(tr)[i].ravel(),E[i].ravel()],1))
    return np.concatenate(out),np.mean(tm)*1e3,max(tm)*1e3,np.mean(ng),max(ng)
if __name__=='__main__':
    with ProcessPoolExecutor(6) as ex: Z=list(ex.map(play2,[(p,s) for p in games(sys.argv[1])[1::2] for s in(0,1)]))
    X=np.concatenate([z[0] for z in Z]); y=X[:,0]>=RAID; p=1-np.exp(-(X[:,1]/2000)**1.3); print('the bot\'s code: ranks right %.3f | a step %.1f ms, worst %.0f (LuaJIT) | lost groups %.1f, most %d'%(auc(y,X[:,1]),np.mean([z[1] for z in Z]),max(z[2] for z in Z),np.mean([z[3] for z in Z]),max(z[4] for z in Z)))
    print('  '.join('says %.0f%% is %.0f%%'%(100*p[m].mean(),100*y[m].mean()) for m in [(p>=l)&(p<h) for l,h in((0,.02),(.02,.05),(.05,.1),(.1,.2),(.2,.35),(.35,.5),(.5,.7),(.7,1.01))]))
