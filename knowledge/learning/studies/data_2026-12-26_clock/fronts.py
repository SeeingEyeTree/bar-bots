"""How many fronts does a side fight on, when do they split and join, where do new tanks go?   (user 2026-12-26: "How many 'fronts' was I fighting on in the mirror game and how and when did I split them up or bring them together")
A group = tanks linked within LINK of each other.  A FRONT = a group of 2+ tanks and 240+ metal that is over 1300 from our eco, or has a tank of theirs within 1500.  A pair or a single one out there counts as a feeler when under that.
A split = a group's tanks stand in two or more groups (2+ tanks each) 15 s later and still 30 s later; a join = the other way round.
python .../fronts.py rows name=infolog m0 m1 [side]      python .../fronts.py sum name=infolog ... """
import sys,os,math,collections as C; H0=os.path.dirname(os.path.abspath(__file__)); sys.path[:0]=[H0,os.path.join(H0,'..','data_2026-12-26_fights')]
import numpy as np, clock_run as K, raids as R, paths as Q
from front_control import core,near
LINK=int(os.environ.get('LINK','800'))
class Game:
    def __init__(s,p,side=0):
        s.U,s.B=R.load(p); s.F=sorted(s.U); s.side=side; s.c={}; s.g={}; s.born={}
        for f in s.F:
            for u,v in s.U[f][side].items():
                if Q.tank(v[0]): s.born.setdefault(u,f)
    def core(s,f,side=None):
        k=(f//450,s.side if side is None else side)
        if k not in s.c: s.c[k]=core(s.B,f,k[1])
        return s.c[k]
    def tanks(s,f,side): return {u:v for u,v in s.U[f][side].items() if Q.tank(v[0])}
    def groups(s,f):
        if f not in s.g:
            t=s.tanks(f,s.side); s.g[f]=[frozenset(g) for g in R.groups(t,LINK)]
        return s.g[f]
    def info(s,f,g):
        t=s.tanks(f,s.side); e=s.tanks(f,1-s.side); L=[t[u] for u in g if u in t]; x,z=Q.med(L); a=s.core(f); b=s.core(f,1-s.side); m=sum(K.ms(v[0]) for v in L); En=[v for v in e.values() if min(math.hypot(v[1]-w[1],v[2]-w[2]) for w in L)<=1500]
        return dict(n=len(L),x=x,z=z,w=m,me=sum(R.cost(v[0]) for v in L),out=near(a,x,z) if len(a) else 0,to=near(b,x,z) if len(b) else 9e9,foe=sum(K.ms(v[0]) for v in En),fn=len(En),kind=C.Counter(v[0] for v in L))
    def fronts(s,f):
        o=[]
        for g in s.groups(f):
            i=s.info(f,g)
            if i['out']>1300 or i['fn']: i['g']=g; i['feel']=i['n']<2 or i['me']<240; o.append(i)
        return sorted(o,key=lambda i:-i['w'])
    def at(s,f): return min(s.F,key=lambda q:abs(q-f))
    def moves(s,m0,m1):
        """[(frame,'split'|'join',parts=[units],groups before/after)]"""
        ev=[]; F=[f for f in s.F if m0*1800<=f<m1*1800]
        for i in range(len(F)-10):
            f,h,k=F[i],F[i+5],F[i+10]
            for kind,a,b,c in(('split',f,h,k),('join',k,h,f)):
                for g in s.groups(a):
                    if len(g)<4: continue
                    pb=[g&q for q in s.groups(b) if len(g&q)>=2]; pc=[g&q for q in s.groups(c) if len(g&q)>=2]
                    if len(pb)<2 or len(pc)<2 or kind=='split' and any(len(g&q)==len(g) for q in s.groups(b)): continue
                    small=sorted(pc,key=len)[:-1]
                    for q in small:
                        if any(e[1]==kind and abs(e[0]-f)<=900 and len(e[2]&q)>=.5*min(len(e[2]),len(q)) for e in ev): continue
                        ev.append((f,kind,q,g))
        return sorted(ev,key=lambda e:e[0])
tm=lambda f:'%d:%02d'%(f//1800,f//30%60)
def where(s,f,x,z):
    a=s.core(f); mz=np.median(a[:,1]); b=s.core(f,1-s.side); t=(near(a,x,z))/(near(a,x,z)+near(b,x,z)); lane='north' if z<mz-1300 else 'south' if z>mz+1300 else 'middle'
    return '%s %s'%(lane,'at their eco' if near(b,x,z)<900 else 'their side' if t>.6 else 'halfway' if t>.4 else 'our side' if near(a,x,z)>1300 else 'our base')
if __name__=='__main__':
    if sys.argv[1]=='rows':
        n,p=sys.argv[2].split('='); s=Game(p,int(sys.argv[5]) if len(sys.argv)>5 else 0); m0,m1=map(float,sys.argv[3:5]); step=int(os.environ.get('STEP','15'))
        for f in range(int(m0*1800),int(m1*1800),step*30):
            f=s.at(f); o=s.fronts(f); tot=sum(K.ms(v[0]) for v in s.tanks(f,s.side).values())
            print(tm(f),'| '+' | '.join('%s%d (%.1fk v %.1fk) %s'%('.' if i['feel'] else '',i['n'],i['w']/1000,i['foe']/1000,where(s,f,i['x'],i['z'])) for i in o),'| home %.0f%%'%(100*(1-sum(i['w'] for i in o)/max(1,tot))))
        for f,k,q,g in s.moves(m0,m1):
            t=s.tanks(f,s.side); q=[u for u in q if u in t] or list(q); i=s.info(f,q) if q[0] in t else None
            if i: print(tm(f),k,len(q),'of',len(g),where(s,f,i['x'],i['z']))
