import json,sys,collections as C
for p in sys.argv[1:]:
    g=C.defaultdict(list)
    for l in open(p):
        s=json.loads(l).get('stun')
        if s: g[tuple(sorted(s['cfg'].items()))].append(s)
    print(p.split('/')[-1])
    for k,v in g.items():
        n=v[0]['n'];w=sum(x['left']>0 and x['sLeft']==0 for x in v);a=[x['left']-x['sLeft'] for x in v];m=sum(a)/len(a);sd=(sum((q-m)**2 for q in a)/len(a))**.5
        print(f"  {dict(k)}: {len(v)} fights, ahead at the end {sum(q>0 for q in a)}/{len(v)}, ours left {sum(x['left'] for x in v)/len(v):.1f} theirs {sum(x['sLeft'] for x in v)/len(v):.1f}, margin {m:+.1f} (+-{sd/len(a)**.5:.1f}) {sum(x['secs'] for x in v)/len(v):.0f}s")
