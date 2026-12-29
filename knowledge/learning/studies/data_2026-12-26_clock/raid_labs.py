"""The raid map with their labs counted less: which recorded raids does it call open, and do those go better?   python .../raid_labs.py <variant index>   (needs paths.py's trips3.json in the scratchpad)"""
import sys,os,math,json; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, places_test as P
S='C:/Users/malco/AppData/Local/Temp/claude/s/532574022365/scratchpad/'; G=P.GM; B=dict(BUDGET=1.2,PER_M=.77,BOTH_S=16,THERE_K=.6)
V=[('bot now',{}),('labs 0',dict(NANO=0,FULL=0)),('labs 0, there 1.0',dict(NANO=0,FULL=0,THERE_K=1.)),('labs 0, there 1.5 in 6 s',dict(NANO=0,FULL=0,THERE_K=1.5,BOTH_S=6)),('labs 0, no there',dict(NANO=0,FULL=0,THERE_K=False,BOTH_S=0)),('labs avg, there 1.0',dict(FULL=2.,NANO=2.,THERE_K=1.))]
if __name__=='__main__':
    nm,c=V[int(sys.argv[1])]
    for k,v in {**B,**c}.items(): G.R[k]=v
    rows=[r for p in(S+'fog2/trips3.json',S+'fognew/trips3.json') for r in json.load(open(p)) if len(r['pic']['bld'])>=5]; O=[[],[]]; U=[0,0]
    for r in rows:
        k=len(P.ask(r)[0])>0; O[k].append(r); u=r['name'][0]=='u' and r['side']==0; U[0]+=u; U[1]+=u and k
    s=''
    for w,L in(('open',O[1]),('shut',O[0])):
        kv=np.array([r['kv'] for r in L],float); m=np.array([r['m'] for r in L],float); lo=np.array([r['lost'] for r in L],float)
        s+=' | %s n %3d: a con or more %2.0f%%, more than its price %2.0f%%, killed per metal %.2f, lost %2.0f%%'%(w,len(L),100*np.mean(kv>=115) if L else 0,100*np.mean(kv>m) if L else 0,kv.sum()/max(1,m.sum()),100*(lo*m).sum()/max(1,m.sum()))
    print('%-26s user raids open %d of %d%s'%(nm,U[1],U[0],s))
