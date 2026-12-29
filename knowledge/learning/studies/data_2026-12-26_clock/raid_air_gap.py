"""The raid map has no air in it: does that show in the raids?  (#354)   python .../raid_air_gap.py   (trips3.json of paths.py in the scratchpad)
Each recorded raid of assault units and others (paths.py): is anything open on the raid map (ground only) when it leaves; and at the way it took, the Shurikens of theirs that can be there in 20 s, less what our fighters and AA keep off, against what stunning the raid takes (1.1 a tank)."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from ground_gaps import *
import json, places_test as P
from concurrent.futures import ProcessPoolExecutor
SC='C:/Users/malco/AppData/Local/Temp/claude/s/532574022365/scratchpad/'
def rows(p):
    d,n=p; q=SC+d+'/'+n+'/infolog.txt'; U,B=R.load(q); o=[]
    for r in json.load(open(SC+d+'/trips3.json')):
        if r['name']!=n or len(r['pic']['bld'])<5 or r['f0'] not in U: continue
        s=r['side']; w=[(h,x,z) for h,x,z,_ in r['way'] if h>=r['f0']] or [(r['f0'],r['x'],r['z'])]; h,x,z=w[0]; c,_=P.ask(r)
        them=airworth(U,B,h,1-s,x,z) if h in U else None; us=airworth(U,B,h,s,x,z)
        o.append((n[0]=='u' and s==0,h,r['n'],r['m'],r['kv'],r['lost'],len(c)>0,them[1],them[0]/200,us[1],us[0]/200,us[3],us[4],sum(q[0]=='corbw' for q in U[r['f']][1-s].values()),r['w']/max(1,r['pic'] and sum(v[2] for v in r['pic']['mv']))))
    return o
if __name__=='__main__':
    J=sorted({(d,r['name']) for d in('fog2','fognew') for r in json.load(open(SC+d+'/trips3.json'))})
    with ProcessPoolExecutor(5) as ex: A=np.array([r for o in ex.map(rows,J) for r in o],float)
    me,f,n,m,kv,lost,op,sh2,go2,sh1,go1,f1,f2,all2,_=A.T; need=1.1*n; ratio=go2/need; con=kv>=115; pr=kv>m
    print(len(A),'raids; open on the map',int(op.sum())); L=lambda t,q:print('%-52s n %3d  lost %2.0f%%  all or nearly all dead %2.0f%%  a con or more %2.0f%%  more than its price %2.0f%%  killed per metal %.2f'%(t,q.sum(),100*(lost*m)[q].sum()/m[q].sum(),100*(lost[q]>=.8).mean(),100*con[q].mean(),100*pr[q].mean(),kv[q].sum()/m[q].sum()) if q.sum()>4 else '%s n %d'%(t,q.sum()))
    for k,o in(('open',op>0),('shut',op==0),('all',op>=0)):
        L(k,o); L('  '+k+', their Shurikens could stun under a third',o&(ratio<.33)); L('  '+k+', a third to all',o&(ratio>=.33)&(ratio<1)); L('  '+k+', all of it',o&(ratio>=1))
        L('  '+k+', our Shurikens left over there: 5+',o&(go1>=5)); L('  '+k+', none',o&(go1<=0))
        L('  '+k+', fighters ours there',o&(f1>f2*1.5+1)); L('  '+k+', theirs',o&(f2>f1*1.5+1))
    y=lost<np.median(lost); print('told by (lost less than the middle raid): open %.2f, their Shurikens left %.2f, ours %.2f, fighters %.2f'%(PR.auc(op,y),PR.auc(-ratio,y),PR.auc(go1/n,y),PR.auc(np.log((f1+1)/(f2+1)),y)))
    late=f>=12600; L('6:00+ before 7:00',~late); L('7:00 on',late)
    v=np.log((go1+3)/(go2+3))
    for a0,a1 in((7,9),(9,11),(11,14)):
        q=(f>=a0*1800)&(f<a1*1800); print('%d-%d min, %d raids: told by open %.2f, their Shurikens %.2f, both Shurikens %.2f, fighters %.2f'%(a0,a1,q.sum(),PR.auc(op[q],y[q]),PR.auc(-ratio[q],y[q]),PR.auc(v[q],y[q]),PR.auc(np.log((f1+1)/(f2+1))[q],y[q])))
