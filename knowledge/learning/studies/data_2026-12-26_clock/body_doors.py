"""How often does the biggest group of Incisors / Brutes / Blitzes have a door open, and where?   CLOCK_FOG=... python .../body_doors.py <name> <side> <from min> <to min> [step s]"""
import sys,os,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, paths as Q, places_test as P, clock_run as K, raids as R
name,side,a,b=sys.argv[1],int(sys.argv[2]),float(sys.argv[3]),float(sys.argv[4]); st=int(sys.argv[5]) if len(sys.argv)>5 else 15
U,B=R.load(os.path.join(K.FOG,name,'infolog.txt')); F=[f for f in sorted(U) if a*1800<=f<=b*1800]; F=[f for i,f in enumerate(F) if i==0 or f//(30*st)!=F[i-1]//(30*st)]
got=dict(K.play(name,side,{},ask={f:(lambda c,f,U,B,lua:(f,Q.ask(c,U,f,side))) for f in F})); n=o=0
for f in F:
    me={u:v for u,v in U[f][side].items() if v[0] in Q.ASSAULT}
    if not me or f not in got: continue
    g=max(R.groups(me),key=lambda q:sum(R.cost(me[u][0]) for u in q)); L=[me[u] for u in g]; x,z=Q.med(L); r=dict(x=x,z=z,n=len(g),w=sum(K.ms(v[0]) for v in L),m=sum(R.cost(v[0]) for v in L),speed=float(np.median([Q.sp(v[0]) for v in L])),pic=dict(got[f],rest=[(v[1],v[2],K.ms(v[0])) for u,v in U[f][side].items() if u not in g and Q.tank(v[0])]))
    c,w=P.ask(r); n+=1; o+=len(c)>0
    print('%s %2d:%02d  %3d units at %5d,%5d  %s'%(name,f//1800,f//30%60,len(g),x,z,'  |  '.join('%d,%d: %d of %d, there in %d s, open %d s'%(q['x'],q['z'],q['got'],q['v'],q['eta'],q['open']) for q in c[:3]) or 'nothing open'))
print('%s: a door open %d of %d looks'%(name,o,n))
