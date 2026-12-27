"""How much of the army is at the fight?  (control_fights.py's json + recordings)   CLOCK_FOG=... python .../fight_share.py cf.json"""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H
J=[r for r in json.load(open(sys.argv[1])) if .3<=r['p']<.8]; o=[]
for n in sorted({r['n'] for r in J}):
    U,B=R.load(os.path.join(K.FOG,n,'infolog.txt')); F=sorted(U)
    for r in J:
        if r['n']!=n: continue
        f=min(F,key=lambda q:abs(q-(r['f0']-90))); v=[]
        for s in(r['s'],1-r['s']):
            t=[(H.M(q[0]),math.hypot(q[1]-r['x'],q[2]-r['z']),Q.sp(q[0])) for q in U[f][s].values() if Q.tank(q[0])]; a=sum(m for m,_,_ in t); v.append((a,sum(m for m,d,_ in t if d<=1300),sum(m for m,d,k in t if (d-500)*1.15/k<=20)))
        o.append(dict(w='user' if n[0]=='u' and r['s']==0 else 'v5' if n[0] in'vn' and r['s']==0 else 'opponents',v=v,k=r['kill'],l=r['lost']))
json.dump(o,open(sys.argv[1].replace('cf','fs'),'w'))
