"""What does air lab time say about later?  (#348)  Each minute, each side: fighters now, added in the last / next 60 s, lost in the next 60 s; can the next minute's output be told; and with few fighters lost, does the sum come out?   python .../air_rate.py <folder with fog*/>"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_sky import *
BT={'corveng':3330,'corvamp':10500,'corbw':2100,'corape':18000,'corhurc':36000,'corshad':5050}
def one(p):
    U,B=R.load(p); fs=sorted(U); first={}; last={}; o=[]
    for f in fs:
        for t in(0,1):
            for u,v in U[f][t].items(): first.setdefault(u,(f,t,v[0])); last[u]=f
    for f in fs:
        if f%1800 or f<10800 or f+3600 not in U: continue
        r=[f]
        for t in(0,1):
            mk=lambda a,b,N:[q[2] for q in first.values() if q[1]==t and a<q[0]<=b and q[2] in N]; fg=[v for v in U[f][t].values() if v[0] in FG]
            r+=[len(fg),len(mk(f-1800,f,FG)),len(mk(f,f+1800,FG)),sum(1 for u,q in first.items() if q[1]==t and q[2] in FG and f<=last[u]<f+1800 and q[0]<=f+1800),sum(BT[n] for n in mk(f-1800,f,BT))/3330,sum(BT[n] for n in mk(f,f+1800,BT))/3330,sum(b[2]==t and b[0]<=f<b[1] and b[3] in('corap','coraap') for b in B.values()),sum(v[0] in FG for v in U[f+1800][t].values()),len(mk(f-1800,f,ATG)),len(mk(f,f+1800,ATG))]
        o.append(r)
    return o
if __name__=='__main__':
    with ProcessPoolExecutor(7) as ex: A=np.array(sum(ex.map(one,games(sys.argv[1])),[]),float)
    m,t=A[:,1:11],A[:,11:21]; S=np.r_[m,t]; c=lambda a,b:np.corrcoef(a,b)[0,1]
    print(len(S),'side-minutes: fighters now %.1f, added in the next minute %.1f, lost %.1f, a minute later %.1f'%(S[:,0].mean(),S[:,2].mean(),S[:,3].mean(),S[:,7].mean()))
    print('next minute\'s fighters told by: last minute\'s fighters %.2f, air lab time (all, in fighters) %.2f, air labs %.2f'%(c(S[:,1],S[:,2]),c(S[:,4],S[:,2]),c(S[:,6],S[:,2])))
    print('next minute\'s air lab time told by: last minute\'s %.2f, air labs %.2f;  medians: %.1f fighters\' worth a minute, %.1f a lab'%(c(S[:,4],S[:,5]),c(S[:,6],S[:,5]),np.median(S[:,5]),np.median(S[:,5]/np.maximum(1,S[:,6]))))
    print('share of air lab time that goes to fighters: %.0f%%'%(100*S[:,2].sum()/S[:,5].sum()))
    d=lambda i:m[:,i]-t[:,i]; print('change of the lead in a minute told by: added %.2f  lost %.2f;   lost told by fighters now %.2f'%(c(d(7)-d(0),d(2)),c(d(7)-d(0),-d(3)),c(d(3),d(0))))
    q=(m[:,3]+t[:,3])<=.25*(m[:,0]+t[:,0]+m[:,2]+t[:,2]); w=d(7)>0; ok=d(7)!=0
    for nm,z in(('quiet minutes (few die)',q),('all',q|True),('fights',~q)):
        z=z&ok; print('%-24s %d: who has more a minute later: count %.2f, + last minute\'s fighters %.2f, + lab time %.2f, + last minute\'s added (true next) %.2f'%(nm,z.sum(),auc(d(0)[z],w[z]),auc((d(0)+d(1))[z],w[z]),auc((d(0)+d(4)*.5)[z],w[z]),auc((d(0)+d(2))[z],w[z])))
