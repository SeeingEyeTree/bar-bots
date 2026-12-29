"""the widget's own settings (ground_math's defaults) v the bot's: raids called open, and how they went; the user's apart"""
import sys,os; sys.path.insert(0,'knowledge/learning/studies/data_2026-12-26_clock')
import json,numpy as np, places_test as P
S='C:/Users/malco/AppData/Local/Temp/claude/s/532574022365/scratchpad/'
V={'widget':{},'widget, labs 0':dict(NANO=0,FULL=0),'bot 17: labs 0, there 1.0':dict(BUDGET=1.2,PER_M=.77,BOTH_S=16,THERE_K=1.,NANO=0,FULL=0)}
for k,v in V[sys.argv[1]].items(): P.GM.R[k]=v
rows=[r for p in('fog2','fognew') for r in json.load(open(S+p+'/trips3.json')) if len(r['pic']['bld'])>=5]
o=np.array([(len(P.ask(r)[0])>0,r['name'][0]=='u' and r['side']==0,r['lost'],r['kv']>=115,r['m'],r['kv']) for r in rows],float)
for n,m in(('open',o[:,0]>0),('shut',o[:,0]==0)): print('%-26s %s n %3d (the user %d) lost %2.0f%%, a con or more %2.0f%%, killed per metal %.2f'%(sys.argv[1],n,m.sum(),o[m,1].sum(),100*(o[m,2]*o[m,4]).sum()/o[m,4].sum(),100*o[m,3].mean(),o[m,5].sum()/o[m,4].sum()))
