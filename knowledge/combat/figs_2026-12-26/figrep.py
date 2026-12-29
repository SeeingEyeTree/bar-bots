import json,sys,collections as C
for p in sys.argv[1:]:
    g=C.defaultdict(list)
    for l in open(p):
        s=json.loads(l).get('stun')
        if s: g[(s['cfg']['go'],s['ns'],s['nf'],s['n'])].append(s)
    m=lambda v,k:sum(x[k] for x in v)/len(v)
    ns=sorted({k[3] for k in g})
    for go in sorted({k[0] for k in g}):
        print(p.split('/')[-1],{1:'SHURIKENS FIRST',2:'THEIR FIGS FIRST',3:'ATTACK-MOVE',4:'FLY THROUGH, ONE POINT',5:'FLY THROUGH, ALT BOX'}[go],'fights',sum(len(v) for k,v in g.items() if k[0]==go),' cell = won% | share of Shurikens killed | ours lost/theirs lost | s')
        for sh,nf in sorted({(k[1],k[2]) for k in g}):
            print(f'  {sh:2d} shuri + {nf:2d} figs: ','   '.join(f"{n}: {100*m(v,'won'):3.0f}% {100-100*m(v,'sLeft')/sh:3.0f}% {n-m(v,'left'):4.1f}/{nf-m(v,'fLeft'):4.1f} {m(v,'secs'):2.0f}s" for n in ns for v in [g[(go,sh,nf,n)]] if v))
