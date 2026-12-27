"""Does an open place on the raid map tell a good raid from a bad one?  (study 2026-12-26_user_mirror2.md)   needs the trips3.json of paths.py in the scratchpad"""
import sys,os,math,json; sys.path.insert(0,'knowledge/learning/studies/data_2026-12-26_clock')
import numpy as np, places_test as P
S='C:/Users/malco/AppData/Local/Temp/claude/s/532574022365/scratchpad/'; G=P.GM; b={k:G.R[k] for k in('NANO','FULL','KEEP','PER_M')}
rows=[r for p in(S+'fog2/trips3.json',S+'fognew/trips3.json') for r in json.load(open(p)) if len(r['pic']['bld'])>=5]
print('raids',len(rows),'of the user',sum(r['name'][0]=='u' and r['side']==0 for r in rows),'example',{k:rows[0][k] for k in('kv','drew','lost','m','w','n')})
for nm,l,k in(('now',1,1.5),('built: LABS .3 KEEP 2',.3,2.)):
    G.R.LABS,G.R.KEEP=l,k; O=[[],[]]
    for r in rows: O[len(P.ask(r)[0])>0].append(r)
    for w,L in(('open',O[1]),('shut',O[0])):
        kv=np.array([r['kv'] for r in L],float); m=np.array([r['m'] for r in L],float); lo=np.array([r['lost'] for r in L],float)
        print('%-15s %s n %3d | killed more than it cost to send %3.0f%% | killed a con or more (115+) %3.0f%% | killed per metal sent %.2f | lost %.2f'%(nm,w,len(L),100*np.mean(kv>m),100*np.mean(kv>=115),kv.sum()/m.sum(),(lo*m).sum()/m.sum()),flush=True)
