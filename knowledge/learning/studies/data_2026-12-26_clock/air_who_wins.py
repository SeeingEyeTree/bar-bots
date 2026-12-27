"""Who wins a fighter fight?  (#346)  Each 15 s and place where 4+ fighters die within 2,000: who loses less, against what could be there in 20 s when it began; do labs help?   python .../air_who_wins.py <folder with fog*/>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_known_map import *
AL=('corap','coraap')
def fights(p):
    U,B=R.load(p); fs=sorted(U); o=[]; D=collections.defaultdict(list)
    for a,b in zip(fs,fs[1:]):
        for t in(0,1):
            for u,v in U[a][t].items():
                if v[0] in SETS['fighters'] and u not in U[b][t]: D[a//450].append((t,float(v[1]),float(v[2])))
    for k,L in D.items():
        f=max(fs[0],k*450)
        while L:
            c=max(L,key=lambda q:sum(math.hypot(q[1]-w[1],q[2]-w[2])<2000 for w in L)); I=[w for w in L if math.hypot(c[1]-w[1],c[2]-w[2])<2000]; L=[w for w in L if w not in I]
            if len(I)<4 or f not in U: break
            x,z=np.mean([w[1] for w in I]),np.mean([w[2] for w in I]); l=[sum(w[0]==t for w in I) for t in(0,1)]; r=[]
            for t in(0,1):
                q=full(U,B,f,t); n=lambda k:sum(w for a,b,v,w in q[k] if math.hypot(a-x,b-z)<=v*20+300); r+=[n('fighters'),n('shurikens'),sum(w for a,b,v,w in q['AA'] if math.hypot(a-x,b-z)<900),sum(b[2]==t and b[0]<=f<b[1] and b[3] in AL for b in B.values()),sum(w for a,b,v,w in q['fighters'] if math.hypot(a-x,b-z)<2000),sum(v[0]=='corvamp' for v in U[f][t].values())]
            o.append(l+r)
    return o
import math
if __name__=='__main__':
    with ProcessPoolExecutor(7) as ex: A=np.array(sum(ex.map(fights,games(sys.argv[1])),[]),float)
    l0,l1=A[:,0],A[:,1]; w=l0<l1; ok=l0!=l1; m,t=A[:,2:8],A[:,8:14]; lg=lambda i,c=1:np.log((m[:,i]+c)/(t[:,i]+c))
    def auc(s): a,b=s[ok&w],s[ok&~w]; return np.mean([(np.sign(q-b)+1).mean()/2 for q in a])
    print(len(A),'fights;  fighters that die: %d'%A[:,:2].sum())
    for n,s in(('fighters that can be there in 20 s',lg(0)),('fighters within 2,000',lg(4)),('+ AA at the place',lg(0)+.5*lg(2,3)),('AA at the place alone',lg(2,3)),('air labs alone',lg(3)),('fighters + labs',lg(0)+.5*lg(3)),('Shurikens alone',lg(1)),('T2 fighters',lg(5))): print('  %-38s %.2f'%(n,auc(s)))
    e=np.abs(np.log((m[:,0]+1)/(t[:,0]+1)))<.4; print('  about even in fighters (%d): more air labs loses less in %.0f%% (%d)'%(e.sum(),100*np.mean((w==(m[:,3]>t[:,3]))[e&ok&(m[:,3]!=t[:,3])]),(e&ok&(m[:,3]!=t[:,3])).sum()))
    print('  about even in fighters: more AA at the place loses less in %.0f%% (%d)'%(100*np.mean((w==(m[:,2]>t[:,2]))[e&ok&(m[:,2]!=t[:,2])]),(e&ok&(m[:,2]!=t[:,2])).sum()))
