"""Were the splits and trips of the user's games the user's own, or v5's (it runs what the user does not touch)?  A trip is the user's when an order of theirs for ground units was given within 500 of the group at any time of the trip (within 1,200 of where it left in the 15 s before).
CLOCK_FOG=<first 12 games> python .../whose_split.py   (order logs: games.py)"""
import sys,os,re,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, games as GM, clock_run as K, paths as Q, paths_report as PR
S=K.FOG; T=[r for r in json.load(open(S+'/trips.json')) if r['side']==0]; SP={(r[1],r[3],r[10]):r for r in json.load(open(S+'/spare.json')) if r[0]=='S' and r[2]==0}; OW=[r for r in json.load(open(S+'/spare.json')) if r[0]=='O' and r[2]==0 and r[1][0]=='u']
C={}
for n,(g,o) in GM.GAMES.items():
    if o: C[n]=[(int(a),comp,float(x),float(z)) for a,comp,x,z in re.findall(r'HCL\] cmd f=(\d+).*? comp=(\S+) cx=(-?\d+) cz=(-?\d+)',open(os.path.join(GM.TMP,'playbot_'+o,'you_infolog.txt'),errors='replace').read()) if re.search(r'corgator|corraid|corban|correap|cormist|corlevlr',comp)]
def own(r):
    return sum(1 for a,_,x,z in C[r['name']] if r['f']-450<=a<=r['way'][-1][0] and min((math.hypot(x-wx,z-wz) for h,wx,wz,_ in r['way'] if abs(h-max(a,r['f']))<=90),default=9e9)<=(500 if a>=r['f'] else 1200))
print('games with an order log:',{n:len(c) for n,c in C.items()}); P=dict(Q.P0); tm=lambda f:'%d:%02d'%(f//1800,f//30%60)
for nm,k in(('the user ordered it',lambda r:own(r)>0),('v5 ordered it',lambda r:own(r)==0)):
    R=[r for r in T if r['name'] in C and k(r)]; s=[SP[r['name'],r['f'],r['f0']] for r in R if (r['name'],r['f'],r['f0']) in SP]; L=[PR.look(r,P) for r in R]; y=[PR.good(r) for r in R]; e=np.array([l['ex'] for r,l in zip(R,L) if r['left'] and None not in l['ex']],float)
    print('%s: trips %d, did well %d%%, eco killed a trip %d, lost of the group %d%% | splits %d: what stays even or better %d of them, falls under 10 points %d'%(nm,len(R),100*np.mean(y),np.mean([r['kv'] for r in R]),100*np.mean([r['lost'] for r in R]),len(s),sum(q[5]>=.45 for q in s),sum(q[4]-q[5]<.1 for q in s)))
    if len(e): print('   on the way: went %.2f straight %.2f quiet %.2f (%d); seconds open AUC %.2f, straight clock %.2f'%(*e.mean(0),len(e),PR.auc([l['stay'] for l in L],y),PR.auc([l['flat'] for l in L],y)))
    for r in R:
        if r['left']: q=SP.get((r['name'],r['f'],r['f0'])); print('     ',r['name'],tm(r['f']),'->',tm(r['f0']),r['comp'],'orders',own(r),'killed',round(r['kv']),'lost %d%%'%(100*r['lost']),'forecast %.2f -> %.2f'%(q[4],q[5]) if q else '')
