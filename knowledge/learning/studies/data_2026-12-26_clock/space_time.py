"""What the middle is worth: TIME (user 2026-12-26: "it does not matter if they push 450 closer since there is so much in front of them ... you are trading the space in the middle for space near the enemy base").
If all of theirs pushed at our base now: T = seconds until their front group is at the 1300 ring; what each side has there by T + 10 (ours without the raid, plus tanks really made by then; theirs all, plus made).  spare = what of ours could have left while we are still BACK x theirs there.
python .../space_time.py splits name=infolog=orderlog ...   |   mirror infolog   |   spare name=infolog ..."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from fronts_events import *
BACK=1.2
def base(s,f,side):
    """the main eco only (an outpost of mexes in the middle is not the base)"""
    k=('b',f//450,side)
    if k not in s.c:
        c=core(s.B,f,side); g=max(R.groups({i:('x',x,z) for i,(x,z) in enumerate(c)},700),key=len); s.c[k]=c[sorted(g)]
    return s.c[k]
def cushion(s,f,away=()):
    c=base(s,f,0); e=s.tanks(f,1); o={u:v for u,v in s.tanks(f,0).items() if u not in away}
    if not e or not o: return None
    G=max(R.groups(e,900),key=lambda g:sum(K.ms(e[u][0]) for u in g)/ (400+near(c,*Q.med([e[u] for u in g])))); gx,gz=Q.med([e[u] for u in G]); d=near(c,gx,gz); q=c[np.argmin(np.hypot(c[:,0]-gx,c[:,1]-gz))]
    v=float(np.median([Q.sp(e[u][0]) for u in G])); T=max(0,d-1300)*1.15/v; k=min(1,1300/max(1,d)); p=(q[0]+(gx-q[0])*k,q[1]+(gz-q[1])*k); H_=T+10
    def there(L,side,away=()):
        w=sum(K.ms(a[0]) for a in L if max(0,math.hypot(a[1]-p[0],a[2]-p[1])-400)*1.15/Q.sp(a[0])<=H_); w2=0
        for u,b in BORN[id(s)][side].items():
            if f<b<=f+H_*30 and u not in away:
                a=s.U[b][side][u]
                if (b-f)/30+max(0,math.hypot(a[1]-p[0],a[2]-p[1])-400)*1.15/Q.sp(a[0])<=H_: w2+=K.ms(a[0])
        return w,w2
    a,a2=there(o.values(),0); b,b2=there(e.values(),1); return dict(T=T,d=d,ours=a+a2,new=a2,theirs=b+b2,spare=a+a2-BACK*(b+b2))
BORN={}
def born(s):
    B={0:{},1:{}}
    for f in s.F:
        for side in(0,1):
            for u,v in s.U[f][side].items():
                if Q.tank(v[0]): B[side].setdefault(u,f)
    BORN[id(s)]=B
def splits(a):
    n,p,l=a.split('='); s=T(p); born(s); H=s.track(5,13); O=orders(l); main=max(H,key=lambda k:sum(len(g) for _,g in H[k]['seq'])); r=[]
    for k,h in H.items():
        if k==main or h['src'] not in H: continue
        F=[f for f,_ in h['seq']]; f=F[0]; g=h['seq'][0][1]; st=[(x,s.state(x,y)) for x,y in h['seq'][::5]]
        if np.mean([any(abs(o[0]-x)<=225 and math.hypot(o[2]-i['x'],o[3]-i['z'])<=900 and .4<=o[1]/i['n']<=2.5 for o in O) for x,i in st])<.3: continue
        m=dict(H[h['src']]['seq']); q=[x for x in m if x>=f]
        if not q: continue
        i=s.state(q[0],m[q[0]]); c=cushion(s,f,g)
        if c: r.append((n,tm(f),i['w']/max(300,i['foe']),c['ours']/max(300,c['theirs']),c['T'],sum(K.ms(s.U[f][0][u][0]) for u in g),c['spare']))
    return r
def spare(a):
    n,p=a.split('=')[:2]; s=T(p); born(s); o={}
    for f in s.F[::5]:
        if 6*1800<=f<12*1800:
            t=s.tanks(f,0); L=base(s,f,1); deep={u for u,v in t.items() if near(L,v[1],v[2])<1500}; c=cushion(s,f,deep)
            if c:
                tot=sum(K.ms(v[0]) for v in t.values()); o.setdefault(f//1800,[]).append((max(0,min(c['spare'],tot))/tot,sum(K.ms(t[u][0]) for u in deep)/tot,c['T'],c['spare']>=2200))
    return '%-6s '%n+' | '.join('%d: could spare %2.0f%%, near their eco %2.0f%%, T %2.0f s'%(m,*(100*np.mean([x[i] for x in q]) for i in(0,1)),np.mean([x[2] for x in q])) for m,q in o.items())
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    if sys.argv[1]=='mirror':
        s=T(sys.argv[2]); born(s)
        for f in range(int(7.5*1800),int(11.5*1800),450):
            f=s.at(f); t=s.tanks(f,0); L=base(s,f,1); c0=base(s,f,0); deep={u for u,v in t.items() if near(L,v[1],v[2])<1500}; c=cushion(s,f,deep); e=s.tanks(f,1)
            W=lambda X:sum((K.ms(v[0])*(np.maximum(0,np.hypot(Q.CX-v[1],Q.CZ-v[2])-300)/Q.sp(v[0])<=8) for v in X.values()),np.zeros((32,32))); A,E=W(t),W(e); ours=(A>E)&(A>900); dB=np.min([np.hypot(Q.CX-x,Q.CZ-z) for x,z in L[::4]],0); dA=np.min([np.hypot(Q.CX-x,Q.CZ-z) for x,z in c0[::4]],0); nr=(dB<=2000); mid=(dA>1300)&(dB>2000)
            print(tm(f),'ground of ours: middle %3d, within 2000 of their eco %3d | their front is %4.0f from our eco, %2.0f s to the ring; there by then ours %.0fk (new %.0fk) v %.0fk | could spare %.0fk, in there %.0fk'%(int((ours&mid).sum()),int((ours&nr).sum()),c['d'],c['T'],c['ours']/1000,c['new']/1000,c['theirs']/1000,c['spare']/1000,sum(K.ms(t[u][0]) for u in deep)/1000))
    else:
        with ProcessPoolExecutor(6) as ex: Z=list(ex.map(splits if sys.argv[1]=='splits' else spare,sys.argv[2:]))
        if sys.argv[1]=='spare': print('\n'.join(Z))
        else:
            for r in sum(Z,[]): print('%-6s %s  middle left at %.1f of what it faces | at our ring when they get there (%2.0f s) %.1f | sent %.1fk, could spare a further %.1fk'%(r[0],r[1],r[2],r[4],r[3],r[5]/1000,r[6]/1000))
