"""fronts.py with each front followed over time.   python .../fronts_track.py line name=infolog m0 m1 [side]   |   sum name=infolog ...   |   new name=infolog ...
Out-front tanks only: over 1300 from our eco, or a tank of theirs within 1000 (else it is on its way out).  Linked within 600.  A front = 3+ tanks and 360+ metal, alive as one group for 15 s.  It keeps its letter in the group that holds most of its tanks.
way out = 0 at our eco, 100 at theirs.   foe = their tank strength within 1500 of any of it."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from fronts import *
class T(Game):
    def outs(s,f):
        t=s.tanks(f,s.side); a=s.core(f); e=np.array([(v[1],v[2]) for v in s.tanks(f,1-s.side).values()],float).reshape(-1,2)
        if not len(a): return {}
        return {u:v for u,v in t.items() if near(a,v[1],v[2])>1300 or len(e) and np.hypot(e[:,0]-v[1],e[:,1]-v[2]).min()<1000}
    def track(s,m0=5,m1=13):
        F=[f for f in s.F if m0*1800<=f<m1*1800]; act={}; hist={}; nid=0; seq=[]
        for f in F:
            o=s.outs(f); G=[set(g) for g in R.groups(o,600)]; G=[g for g in G if len(g)>=3 and sum(R.cost(o[u][0]) for u in g)>=360]; new={}; used=set()
            pairs=sorted(((len(g&q),k,i) for k,(q,_) in act.items() for i,g in enumerate(G) if g&q),key=lambda p:(-p[0],p[1]))
            for n,k,i in pairs:
                if k in new or i in used: continue
                new[k]=(G[i],f); used.add(i)
            for i,g in enumerate(G):
                if i not in used:
                    src=max(act,key=lambda k:len(act[k][0]&g),default=None); src=src if src is not None and len(act[src][0]&g)>=.4*len(g) else None
                    new[nid]=(g,f); hist[nid]=dict(born=f,src=src,seq=[]); nid+=1
            for k,(q,h) in act.items():
                if k not in new and f-h<=360: new[k]=(q,h)
                elif k not in new:
                    into=max((j for j in new if new[j][1]==f),key=lambda j:len(new[j][0]&q),default=None); hist[k]['into']=into if into is not None and len(new[into][0]&q)>=.4*max(1,len([u for u in q if u in o])) and new[into][0]&q else 'dead'
            for k,(g,h) in new.items():
                if h==f: hist[k]['seq'].append((f,g))
            act=new
        s.h={k:h for k,h in hist.items() if len(h['seq'])>=6}; return s.h
    def state(s,f,g):
        i=s.info(f,g); i['deep']=100*i['out']/max(1,i['out']+i['to']); return i
def line(n,p,m0,m1,side=0):
    s=T(p,side); H=s.track(m0,m1); N={k:chr(65+i) if i<26 else 'z%d'%i for i,k in enumerate(sorted(H,key=lambda k:H[k]['born']))}
    for k in N:
        h=H[k]; a=s.state(*h['seq'][0]); b=s.state(*h['seq'][-1]); print(N[k],tm(h['seq'][0][0]),'-',tm(h['seq'][-1][0]),'from',N.get(h['src'],'new'),'->',N.get(h.get('into'),h.get('into','(end)')),'| starts %d tanks %.1fk v %.1fk %s | ends %d %.1fk v %.1fk %s'%(a['n'],a['w']/1000,a['foe']/1000,where(s,h['seq'][0][0],a['x'],a['z']),b['n'],b['w']/1000,b['foe']/1000,where(s,h['seq'][-1][0],b['x'],b['z'])))
    for f in range(int(m0*1800),int(m1*1800),450):
        f=s.at(f); r=[]
        for k in N:
            q=[g for h,g in H[k]['seq'] if h==f]
            if q:
                i=s.state(f,q[0]); b=[g for h,g in H[k]['seq'] if h==s.at(f-450)]; d=i['deep']-s.state(s.at(f-450),b[0])['deep'] if b else 0
                r.append('%s %d: %.1f v %.1fk at %.0f%% (%+.0f) %s'%(N[k],i['n'],i['w']/1000,i['foe']/1000,i['deep'],d,where(s,f,i['x'],i['z']).split()[0]))
        print(tm(f),' | '.join(r))
def cnt(a):
    n,p=a.split('=')[:2]; s=T(p,1 if n.endswith('_foe') else 0); s.track(6,13); o={}
    for f in s.F:
        if 6*1800<=f<13*1800: o.setdefault(f//1800,[]).append(sum(any(h==f for h,_ in H['seq']) for H in s.h.values()))
    A=[v for q in o.values() for v in q]; sh=[]
    for f in s.F[::5]:
        if 7*1800<=f<13*1800:
            L=sorted((sum(K.ms(s.U[f][s.side][u][0]) for u in g) for H in s.h.values() for h,g in H['seq'] if h==f),reverse=True)
            if len(L)>1: sh.append(1-L[0]/sum(L))
    return '%-10s '%n+' '.join('%d: %.1f'%(m,np.mean(q)) for m,q in o.items())+' | 0 %.0f%% 1 %.0f%% 2 %.0f%% 3 %.0f%% 4+ %.0f%% of the time | when 2+: share NOT in the biggest %.0f%%'%(*[100*np.mean([a==k for a in A]) for k in(0,1,2,3)],100*np.mean([a>=4 for a in A]),100*np.mean(sh or [0]))
if __name__=='__main__':
    if sys.argv[1]=='line': n,p=sys.argv[2].split('='); line(n,p,float(sys.argv[3]),float(sys.argv[4]),int(sys.argv[5]) if len(sys.argv)>5 else 0)
    else:
        from concurrent.futures import ProcessPoolExecutor
        with ProcessPoolExecutor(6) as ex: print('\n'.join(ex.map(cnt,sys.argv[2:])))
