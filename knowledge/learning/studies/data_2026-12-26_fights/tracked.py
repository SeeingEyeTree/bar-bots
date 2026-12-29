"""python tracked.py <from_min> <to_min> <infolog> ... : enemy ground fighters on our half (nearer our first buildings than theirs; tanks and scouts), one look every 3 s.
seen   one of our units or buildings within 600 (roughly sight; radar and ground height are not counted)   |  met  one of our tanks within 700
tank near = median distance of our nearest tank to an enemy TANK there  |  even = our tank metal within 900 of it is worth at least its group's"""
import sys,math; sys.path.insert(0,__file__.replace('\\','/').rsplit('/',1)[0])
import raids as r
def one(p,a,b):
    U,B=r.load(p); q=[x for x in B.values() if x[0]<900]; c=lambda t:(sum(x[4] for x in q if x[2]==t)/max(1,sum(x[2]==t for x in q)),sum(x[5] for x in q if x[2]==t)/max(1,sum(x[2]==t for x in q))); h,e=c(0),c(1)
    n=s=m=ev=tn=0; D=[]; own=0;tanks=0;fw=0
    for f in sorted(U):
        if not a*1800<=f<b*1800: continue
        mine=[v for v in U[f][0].values()]; T=[v for v in mine if v[0] not in r.NO and v[0]!='corfav']; bs=[x for x in B.values() if x[2]==0 and x[0]<=f<x[1]]
        foe=[v for v in U[f][1].values() if v[0] not in r.NO]
        for v in T: tanks+=1; fw+=math.hypot(v[1]-e[0],v[2]-e[1])<math.hypot(v[1]-h[0],v[2]-h[1])
        for v in foe:
            if math.hypot(v[1]-h[0],v[2]-h[1])>=math.hypot(v[1]-e[0],v[2]-e[1]): continue
            n+=1; s+=any(math.hypot(w[1]-v[1],w[2]-v[2])<600 for w in mine) or any(math.hypot(x[4]-v[1],x[5]-v[2])<600 for x in bs)
            d=min([math.hypot(w[1]-v[1],w[2]-v[2]) for w in T] or [9999]); m+=d<700
            if v[0]!='corfav':
                D.append(d); tn+=1; g=sum(r.cost(w[0]) for w in foe if w[0]!='corfav' and math.hypot(w[1]-v[1],w[2]-v[2])<450); ev+=sum(r.cost(w[0]) for w in T if math.hypot(w[1]-v[1],w[2]-v[2])<900)>=g
    D.sort(); return n,s,m,D[len(D)//2] if D else -1,ev,tn,fw/max(1,tanks)
if __name__=='__main__':
    a,b=float(sys.argv[1]),float(sys.argv[2])
    for p in sys.argv[3:]:
        n,s,m,d,ev,tn,fw=one(p,a,b); k=max(1,n); print('  %-20s enemy unit-looks on our half %4d  seen %3d%%  met %3d%% | tanks %4d: nearest of ours %4d, even or better %3d%% | our tanks on their half %3d%%'%(p.split('/')[-2][-19:],n,100*s/k,100*m/k,tn,d,100*ev/max(1,tn),100*fw))
