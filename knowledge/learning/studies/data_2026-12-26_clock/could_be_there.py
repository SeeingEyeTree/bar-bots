"""Each raid on the bot (games 13-16): our strength that could be where it arrives within 30 s, and what was there when it did.   python .../could_be_there.py <folder with fogNN/>"""
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from their_raid_map import *
import math
r_=[]
for n in(13,14,15,16):
    U,B=R.load(f'{sys.argv[1]}/fog{n}/m_game{n}/infolog.txt'); F=sorted(U)
    for r in R.run(f'{sys.argv[1]}/fog{n}/m_game{n}/infolog.txt',1,6,11.83):
        f=min(F,key=lambda q:abs(q-r['f0']+900)); us=[U[f][1][u] for u in r['u'] if u in U[f][1]]; w=sum(K.ms(v[0]) for v in us if Q.tank(v[0])); 
        if r['m']<240 or not w: continue
        can=sum(K.ms(v[0]) for v in U[f][0].values() if Q.tank(v[0]) and max(0,math.hypot(v[1]-r['x0'],v[2]-r['z0'])-500)*1.15/Q.sp(v[0])<=30)
        h=min(F,key=lambda q:abs(q-r['f0'])); did=sum(K.ms(v[0]) for v in U[h][0].values() if Q.tank(v[0]) and math.hypot(v[1]-r['x0'],v[2]-r['z0'])<=500); r_.append((can/w,did/w))
print(len(r_),'could be there in 30 s: median x%.1f the raid, 1.5x or more in %.0f%% | was there when it arrived: median x%.1f, 1.5x or more in %.0f%%'%(np.median([a for a,_ in r_]),100*np.mean([a>=1.5 for a,_ in r_]),np.median([b for _,b in r_]),100*np.mean([b>=1.5 for _,b in r_])))
