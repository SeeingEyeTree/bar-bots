"""How much lab time may go to air-to-ground?  (#348, user 2026-12-27: "if I spend lab time on shuriken instead of figs will I still be able to protect them")
free = 1 - (their fighters + all their labs could add in a minute - our fighters) / what our labs can add;  spent = the share of our air lab time that went to air-to-ground in that minute.   python .../air_free.py <folder>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_rate import *
def dead(p):
    U,B=R.load(p); fs=sorted(U); first={}; last={}; o=[]
    for f in fs:
        for t in(0,1):
            for u,v in U[f][t].items():
                if v[0] in BT: first.setdefault(u,(f,t,v[0])); last[u]=f
    for f in fs:
        if f%1800 or f<10800 or f+3600 not in U: continue
        n=lambda g,t,N:sum(v[0] in N for v in U[g][t].values()); mk=lambda t,N,a=0:sum(BT[q[2]] for q in first.values() if q[1]==t and f+a<q[0]<=f+a+1800 and q[2] in N)/3330; lb=lambda t:sum(b[2]==t and b[0]<=f<b[1] and b[3] in('corap','coraap') for b in B.values())
        for t in(0,1):
            e=1-t; us,th=n(f,t,FG),n(f,e,FG); L=[max(1,mk(s,BT,-1800)) for s in(t,e)]; L4=[max(1,4.1*lb(s)) for s in(t,e)]; al=mk(t,BT)
            at=[u for u,q in first.items() if q[1]==t and q[2] in ATG and q[0]<=f+1800 and last[u]>=f]; d=sum(last[u]<f+3600-90 for u in at)
            if al<3: continue
            o.append((us,th,*L,*L4,mk(t,ATG)/al,n(f+1800,t,FG),n(f+1800,e,FG),len(at),d,n(f+3600,t,FG),n(f+3600,e,FG),mk(e,FG)/max(1,mk(e,BT))))
    return o
if __name__=='__main__':
    with ProcessPoolExecutor(7) as ex: A=np.array(sum(ex.map(dead,games(sys.argv[1])),[]),float)
    us,th,a,b,a4,b4,sp,n1,m1,at,d,n2,m2,foe=A.T
    for nm,x,y in(('all their labs on fighters, by lab time',a,b),('all their labs on fighters, 4.1 a lab',a4,b4),('half of theirs, 4.1 a lab',a4,.5*b4)):
        fr=1-(th+y-us)/x; print(nm,' free: median %.2f'%np.median(fr))
        for k,q in(('spent less than free',sp<=fr),('spent up to .3 over',(sp>fr)&(sp<=fr+.3)),('spent .3+ over',sp>fr+.3)): print('   %-22s %3d minutes: ahead in fighters after 1 min %.0f%%, 2 min %.0f%%;  air-to-ground dead within 2 min %.0f%%'%(k,q.sum(),100*(n1>m1)[q].mean(),100*(n2>m2)[q].mean(),100*d[q].sum()/max(1,at[q].sum())))
    e=np.abs(np.log((us+1)/(th+1)))<.4; fr=1-(th+b4-us)/a4
    for k,q in(('spent less than free',sp<=fr),('over',sp>fr)): print('about even in fighters, %s (%d): ahead after 1 min %.0f%%, 2 min %.0f%%, air-to-ground dead %.0f%%'%(k,(q&e).sum(),100*(n1>m1)[q&e].mean(),100*(n2>m2)[q&e].mean(),100*d[q&e].sum()/max(1,at[q&e].sum())))
