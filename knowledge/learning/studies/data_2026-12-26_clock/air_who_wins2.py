"""The same fights by the share each side loses of the fighters it had within 2,000 (or that could come), and how many fly there 21 s later."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_who_wins import *
if __name__=='__main__':
    with ProcessPoolExecutor(7) as ex: A=np.array(sum(ex.map(fights,games(sys.argv[1])),[]),float)
    m,t=A[:,2:8],A[:,8:14]; sm,st=A[:,0]/np.maximum(m[:,0],A[:,0]),A[:,1]/np.maximum(t[:,0],A[:,1]); ok=np.abs(sm-st)>.05; w=sm<st; lg=lambda i,c=1:np.log((m[:,i]+c)/(t[:,i]+c))
    au=lambda s:np.mean([(np.sign(q-s[ok&~w])+1).mean()/2 for q in s[ok&w]])
    for n,s in(('fighters in 20 s',lg(0)),('fighters within 2,000',lg(4)),('AA at the place',lg(2,3)),('fighters + AA',lg(0)+lg(2,3)),('air labs',lg(3)),('fighters + labs',lg(0)+.5*lg(3)),('T2 fighters',lg(5))): print('share lost: %-24s %.2f'%(n,au(s)))
    z=np.abs(lg(2,3))<.2
    for lo,hi in((-9,-.7),(-.7,-.2),(-.2,.2),(.2,.7),(.7,9)):
        for nm,g in(('AA about even / none',z),):
            q=g&(lg(0)>=lo)&(lg(0)<hi); print('  %s, fighters ratio %.1f-%.1f: ours lost %.2f for 1 of theirs (%d fights)'%(nm,np.exp(max(lo,-3)),np.exp(min(hi,3)),A[q,0].sum()/max(1,A[q,1].sum()),q.sum()))
    for nm,q in(('more AA of ours there',lg(2,3)>.5),('more AA of theirs there',lg(2,3)<-.5)): print('  %s: we lose %.2f for 1 (%d fights), our fighters / theirs %.1f'%(nm,A[q,0].sum()/A[q,1].sum(),q.sum(),m[q,0].sum()/max(1,t[q,0].sum())))
