"""Air control = fighters and lab time (#348, user 2026-12-27: "It is more about fig count and rate, the atg is just what you do with a won air").   python .../air_sky.py <folder with fog*/>
LIVE  every 15 s, each Shuriken / Wasp / bomber within 1,500 of an enemy tank or building: does it die in the next 15 s?  by the fighters that can be there v the old Shuriken map
LATER who has more fighters 60 / 120 s on: count now;  + what was added lately;  + all air lab time as if it made fighters        FIGHT share of fighters lost"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_known_map import *
import math
ATG=('corbw','corape','corshad','corhurc'); FG={'corveng':1.,'corvamp':1.}
def auc(s,y): 
    s,y=np.asarray(s,float),np.asarray(y,bool); o=np.argsort(s,kind='stable'); u,inv,c=np.unique(s,return_inverse=True,return_counts=True); r=(np.cumsum(c)-(c-1)/2)[inv]; n=y.sum(); return (r[y].sum()-n*(n+1)/2)/max(1,n*(~y).sum())
def one(p):
    U,B=R.load(p); fs=sorted(U); first={}; J=[]; LV=[]; LT=[]
    for f in fs:
        for t in(0,1):
            for u,v in U[f][t].items(): first.setdefault(u,(f,t,v[0]))
    made=lambda t,f,w,names:sum(1 for q in first.values() if q[1]==t and f-w<q[0]<=f and q[2] in names)
    lab=lambda t,f:sum(b[2]==t and b[0]<=f<b[1] and b[3] in('corap','coraap') for b in B.values())
    for f in fs:
        if f<9000 or f%450 or f+450 not in U: continue
        fg=[np.array([(float(v[1]),float(v[2]),SP[v[0]],v[0]=='corvamp') for v in U[f][t].values() if v[0] in FG] or np.zeros((0,4))) for t in(0,1)]
        al=[full(U,B,f,t) for t in(0,1)]; mk=[(made(t,f,1800,FG),made(t,f,1800,ATG)) for t in(0,1)]; lb=[lab(t,f) for t in(0,1)]
        if f%900==0 and f+3600 in U and f>=10800:
            n=lambda g,t:sum(v[0] in FG for v in U[g][t].values()); LT.append((*[n(f,t) for t in(0,1)],*[n(f+1800,t) for t in(0,1)],*[n(f+3600,t) for t in(0,1)],*mk[0],*mk[1],*lb,f))
        for t in(0,1):
            foe=np.array([(float(v[1]),float(v[2])) for v in U[f][1-t].values() if Q.tank(v[0])]+[(float(b[4]),float(b[5])) for b in B.values() if b[2]==1-t and b[0]<=f<b[1]] or [(1e9,1e9)])
            C=collections.defaultdict(list)
            for u,v in U[f][t].items():
                if v[0] in ATG:
                    x,z=float(v[1]),float(v[2])
                    if ((foe[:,0]-x)**2+(foe[:,1]-z)**2).min()<2250000: C[(int(x//700),int(z//700))].append((x,z,u not in U[f+450][t]))
            for L in C.values():
                x,z=np.mean([q[0] for q in L]),np.mean([q[1] for q in L]); r=[]
                for T in(0,5,10,20): r+=[sum(np.hypot(fg[s][:,0]-x,fg[s][:,1]-z)<=fg[s][:,2]*T+(900 if T==0 else 300)) for s in(t,1-t)]
                aa=[sum(w for a,b,v,w in al[s]['AA'] if math.hypot(a-x,b-z)<900) for s in(t,1-t)]; sh=[sum(1 for a,b,v,w in al[s]['shurikens'] if math.hypot(a-x,b-z)<5700) for s in(t,1-t)]
                g,h=r[6],r[7]; sk=lambda s,f,g:s*(f+1)/(g+1) if g>f else s; old=math.log((200*max(0,sk(sh[0],g,h)-2.5*aa[1])+300)/(200*max(0,sk(sh[1],h,g)-2.5*aa[0])+300))
                LV.append((len(L),sum(q[2] for q in L),*r,*aa,old,mk[t][0],mk[1-t][0],lb[t],lb[1-t],len(L)))
    return os.path.basename(os.path.dirname(p)),LV,LT
if __name__=='__main__':
    G=games(sys.argv[1])
    with ProcessPoolExecutor(7) as ex: Z=list(ex.map(one,G))
    import pickle; pickle.dump(Z,open(sys.argv[1]+'/air_sky.pkl','wb'))
    un=set(sorted(n for n,_,_ in Z)[1::2]); A=np.array(sum((L for n,L,_ in Z),[]),float); wt=A[:,0]; dead=A[:,1]; X=np.repeat(A,wt.astype(int),0); y=np.concatenate([[1]*int(d)+[0]*int(n-d) for n,d in zip(wt,dead)])>0
    print('LIVE  %d air-to-ground, %.0f%% die in 15 s   (0.5 = coin)'%(len(y),100*y.mean())); lg=lambda a,b:np.log((X[:,a]+1)/(X[:,b]+1))
    for n,s in(('old map (Shurikens)',-X[:,12]),('their AA at the place',X[:,11]),('fighters within 900',-lg(2,3)),('fighters in 5 s',-lg(4,5)),('fighters in 10 s',-lg(6,7)),('fighters in 20 s',-lg(8,9)),('their fighters in 5 s, count',X[:,5]),('fighters 5 s + AA',-lg(4,5)+.5*np.log(1+X[:,11])),('fighters 10 s + AA',-lg(6,7)+.5*np.log(1+X[:,11])),('fighters 20 s + AA',-lg(8,9)+.5*np.log(1+X[:,11]))): print('   %-32s %.2f'%(n,auc(s,y)))
    for a,b,nm in((6,7,'10 s'),(8,9,'20 s')):
        print('   die in 15 s by fighters in %s, ours / theirs:'%nm,'  '.join('%s %.0f%% (%d)'%(k,100*y[q].mean(),q.sum()) for k,q in((k,(lg(a,b)>=lo)&(lg(a,b)<hi)&(X[:,11]==0)) for k,lo,hi in(('<0.5',-9,-.7),('0.5-0.8',-.7,-.2),('even',-.2,.2),('1.2-2',.2,.7),('2+',.7,9)))),' (no AA there)')
    T=np.array(sum((L for n,_,L in Z),[]),float); l=lambda a,b:np.log((a+1)/(b+1)); f,g=T[:,0],T[:,1]
    print('LATER %d moments'%len(T))
    for q,(i,j) in(('60 s',(2,3)),('120 s',(4,5))):
        y2=l(T[:,i],T[:,j]); k=1 if q=='60 s' else 2; ev=np.abs(l(f,g))<.4
        C={'count now':l(f,g),'+ fighters added in the last 60 s':l(f+k*T[:,6],g+k*T[:,8]),'+ all air lab time as fighters':l(f+k*(T[:,6]+T[:,7]),g+k*(T[:,8]+T[:,9])),'+ 2 a lab a minute':l(f+2*k*T[:,10],g+2*k*T[:,11])}
        for n,s in C.items(): print('   %s on: %-36s who has more %.2f, about even now %.2f (%d);  off by %.2f'%(q,n,auc(s,y2>0),auc(s[ev],y2[ev]>0),ev.sum(),np.abs(s-y2).mean()))
