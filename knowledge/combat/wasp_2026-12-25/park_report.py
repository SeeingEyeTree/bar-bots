import json,sys,collections
g=collections.defaultdict(list)
for l in open(sys.argv[1]):
    r=json.loads(l); s=r.get('stun')
    if s: g[(s['foe'],json.dumps(s.get('cfg') or {},sort_keys=True))].append(s)
m=lambda v:sum(v)/max(1,len(v))
for k,v in sorted(g.items()):
    A=lambda s:m([x['hpAt'].get(s,x['hp']) if isinstance(x['hpAt'],dict) else -1 for x in v])
    print(k[0],k[1][:60],'n',len(v),'landed %.1f teeth %.0f left %.1f hp@5/10/20/40 %.2f %.2f %.2f %.2f half %s dead %s figs %.1f'%(m([x.get('down') or 0 for x in v]),m([x['teeth'] for x in v]),m([x['left'] or 0 for x in v]),A('s5'),A('s10'),A('s20'),A('s40'),[round(x['half']) for x in v],[round(x['dead']) for x in v],m([x['figs'] for x in v])))
