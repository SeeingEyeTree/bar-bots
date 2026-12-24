import json,sys,statistics as st
from collections import defaultdict
C=dict(corbw=58,armflash=110,corgator=120,corak=43,armpw=54,corraid=235,corthud=140,armsam=150,cormist=155,armjeth=125,corcrash=125,armstump=225)
g=defaultdict(lambda:defaultdict(list)); order=[]
for p in sys.argv[1:]:
    for l in open(p):
        r=json.loads(l); s=r.get('stun')
        if not s: continue
        if s['foe'] not in order: order.append(s['foe'])
        g[s['foe']][s['n']].append(s)
def ok(s,lo): return s['held']>=.95 and 0<=s['t90']<=8 and s['loss']<=lo*s['n']
key=lambda f:(('+' in f) or f.startswith('cormist'),f.split(':')[0],sum(C[p.split(':')[0]]*int(p.split(':')[1]) for p in f.split('+')))
print('%-24s %5s | N for stun+hold (loss there) | N with <=20%% lost (loss, metal ratio) | per N: held%%/lost'%('raid','metal'))
for f in sorted(order,key=key):
    m=sum(C[p.split(':')[0]]*int(p.split(':')[1]) for p in f.split('+')); d=g[f]; Ns=sorted(d)
    def first(lo):
        for i,n in enumerate(Ns):
            if all(sum(ok(s,lo) for s in d[k])>=.75*len(d[k]) for k in Ns[i:i+2]): return n
    a,b=first(9),first(.2); L=lambda n:st.mean(s['loss'] for s in d[n])
    print('%-24s %5d | %4s (%s) | %4s (%s, %s) | '%(f,m,a or '>50','%.1f'%L(a) if a else '-',b or '>50','%.1f'%L(b) if b else '-','%.2f'%(b*58/m) if b else '-')+' '.join('%d:%d/%.0f'%(n,100*st.mean(s['held'] for s in d[n]),L(n)) for n in Ns))
