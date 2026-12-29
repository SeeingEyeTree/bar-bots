"""Raid map with the bot's settings (labs not counted, #339) x the air near the raid (#354): what each says.   python .../raid_air_both.py   (trips3.json in the scratchpad)"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import raid_air_gap as RG
from raid_air_gap import *
BOT=dict(BUDGET=1.2,PER_M=.77,BOTH_S=16,THERE_K=1.,NANO=0,FULL=0)
for k,v in BOT.items(): P.GM.R[k]=v
if __name__=='__main__':
    J=sorted({(d,r['name']) for d in('fog2','fognew') for r in json.load(open(SC+d+'/trips3.json'))})
    with ProcessPoolExecutor(5) as ex: A=np.array([r for o in ex.map(rows,J) for r in o],float)
    me,f,n,m,kv,lost,op,sh2,go2,sh1,go1,f1,f2,*_=A.T; stop=go2>=1.1*n; cover=go1>=5
    for o,on in((op>0,'open'),(op==0,'shut')):
        for q,qn in((~stop,'their Shurikens cannot stop it'),(stop,'they can')): 
            for c,cn in((cover,'ours over it 5+'),(~cover,'ours not')):
                z=o&q&c; print('%-5s %-31s %-16s n %3d'%(on,qn,cn,z.sum()),'lost %2.0f%%  a con or more %2.0f%%  killed per metal %.2f  the user %d'%(100*(lost*m)[z].sum()/m[z].sum(),100*(kv[z]>=115).mean(),kv[z].sum()/m[z].sum(),me[z].sum()) if z.sum()>4 else '')
        z=o&~stop; print('   ',on,'cannot stop: lost %.0f%%, con %.0f%% (%d)'%(100*(lost*m)[z].sum()/m[z].sum(),100*(kv[z]>=115).mean(),z.sum())); z=o&stop; print('   ',on,'can stop: lost %.0f%%, con %.0f%% (%d)'%(100*(lost*m)[z].sum()/m[z].sum(),100*(kv[z]>=115).mean(),z.sum()))
