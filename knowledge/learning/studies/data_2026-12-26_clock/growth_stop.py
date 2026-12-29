"""How much, and for how long, does a side's building stop when its cons die?   python .../growth_stop.py <folder with fog*/>
Every 15 s from 5:00, each side: the share of its cons that dies in the next 15 s to the enemy, and the eco it adds per 30 s after that, against its own pace in the minute before (x the usual pace-on-pace change with few cons lost).  Not both ways: what else hits it at that time counts too.
GROW: how fast eco grows, and what a stop of 30 / 60 / 180 s is worth as a lead"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from growth_case import *
def one(p):
    U,B=R.load(p); fs=sorted(U); o=[]; gr=[]
    for s in(0,1):
        E=np.array([(b[0],b[1],val(b[3])) for b in B.values() if b[2]==s and CAT.get(b[3])=='eco' and b[1]-b[0]>=450],float); add=lambda a,b:E[(E[:,0]>a)&(E[:,0]<=b),2].sum(); has=lambda f:E[(E[:,0]<=f)&(E[:,1]>f),2].sum()
        for f in range(9000,min(int(fs[-1])-5850,25200),450):
            if f not in U or f+450 not in U: continue
            c={u for u,v in U[f][s].items() if v[0] in R.BLD}
            if len(c)<4: continue
            pace=add(f-1800,f)/2
            if pace<=0: continue
            low=sum(1 for q in range(f-1800,f,450) if q in U and len({u for u,v in U[q][s].items() if v[0] in R.BLD}-set(U[q+450][s]))>=.2*len(c)); mil=[sum(H.M(v[0]) for v in U[f][t].values() if Q.tank(v[0])) for t in(s,1-s)]
            lost=E[(E[:,1]>f)&(E[:,1]<=f+1800),2].sum()/max(1,has(f)); o.append((f/1800,len(c-set(U[f+450][s]))/len(c),len(c),low,mil[0]/max(1,mil[1]),lost,*[add(f+450+a,f+450+a+900)/pace for a in(0,900,1800,2700,3600)]))
        for f in range(7200,min(int(fs[-1])-1800,25200),1800): gr.append((f/1800,has(f),add(f,f+1800)))
    return o,gr
if __name__=='__main__':
    with ProcessPoolExecutor(6) as ex: Z=list(ex.map(one,games(sys.argv[1])))
    a=np.array([r for z in Z for r in z[0]],float); g=np.array([r for z in Z for r in z[1]],float)
    print('eco added per 30 s, against the pace of the minute before, 0-30 / 30-60 / 60-90 / 90-120 / 120-150 s after')
    for lo,hi in((0,.001),(.001,.1),(.1,.2),(.2,.35),(.35,.5),(.5,1.01)):
        z=(a[:,1]>=lo)&(a[:,1]<hi)&(a[:,3]==0)
        if z.sum()>4: print('  %3.0f-%3.0f%% of the cons die in 15 s: n %4d, eco lost in the next 60 s %4.1f%%, pace %s   (of those with under 5%% eco lost: %s)'%(100*lo,min(100,100*hi),z.sum(),100*np.median(a[z,5]),'  '.join('%.2f'%np.median(a[z,6+i]) for i in range(5)),'  '.join('%.2f'%np.median(a[z&(a[:,5]<.05),6+i]) for i in range(5)) if (z&(a[:,5]<.05)).sum()>4 else '-'))
    for lo,hi in((4,6),(6,8),(8,10),(10,12),(12,14)):
        q=g[(g[:,0]>=lo)&(g[:,0]<hi)&(g[:,1]>0)]; r=np.median(q[:,2]/q[:,1]); print('GROW min %d-%d: +%.0f%% a minute; the lead from a stop of 30 s %.2fx, 60 s %.2fx, 180 s %.2fx'%(lo,hi,100*r,(1+r)**.5,1+r,(1+r)**3))
