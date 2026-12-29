import json,glob,math,statistics as st
from collections import defaultdict
small={'armpw','corak'}; aa={'armsam','cormist','armjeth','corcrash'}
g=defaultdict(list)
for f in glob.glob('knowledge/combat/stun_2026-12-22/*.jsonl'):
    if 'control' in f: continue
    for l in open(f):
        s=json.loads(l)['stun']; r=0;a=0;h=0
        for p in s['foe'].split('+'):
            u,c=p.split(':');c=int(c)
            r+=c*(2 if u in aa else .6 if u in small else .9); a+=c if u in aa else 0
        x=s['n']/math.ceil(r-1e-9); k='AA' if a else 'no'
        b=min([.25,.5,.75,1,1.25,1.5,2,99],key=lambda e:(e<x-1e-9,e))
        g[k,b].append((s['held']>=.95,s['held'],s['loss']/s['n'],s['loss']/a if a else 0,s['foe'],s['n']))
for k in sorted(g):
    v=g[k]; print(k,'<=%s x rule'%k[1],'n',len(v),'held>=95%%: %d%%'%(100*st.mean(x[0] for x in v)),'mean held %d%%'%(100*st.mean(x[1] for x in v)),'lost %d%%'%(100*st.mean(x[2] for x in v)),'per AA %.1f'%st.mean(x[3] for x in v))
