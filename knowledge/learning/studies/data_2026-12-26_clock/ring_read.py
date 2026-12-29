import sys,json,numpy as np
J=[r for p in sys.argv[1:] for r in json.load(open(p))]
def auc(s,y): s,y=np.array(s,float),np.array(y,bool); o=np.argsort(np.argsort(s,kind='stable')); from_=lambda:0; r=np.array([(s<v).sum()+.5*(s==v).sum() for v in s]); n=y.sum(); return (r[y].sum()-n*n/2)/(n*(len(y)-n)) if 0<n<len(y) else float('nan')
for w,c in(('user','u'),('v5','vn')):
    a=[r for r in J if r['n'][0] in c]; y=[r['hurt']>=300 for r in a]; P=lambda k,v:100*np.mean([r[k]>v for r in a])
    print('%-5s %3d looks: some of the ring theirs %2d%%, a quarter of it %2d%% | without the main group %2d%%, a quarter %2d%% | hurt (300+) in the next 30 s %2d%% | tells it: share lost %.2f, deficit %.2f, without the main group %.2f %.2f'%(w,len(a),P('lost',0),P('lost',.25),P('lost0',0),P('lost0',.25),100*np.mean(y),auc([r['lost'] for r in a],y),auc([r['worst'] for r in a],y),auc([r['lost0'] for r in a],y),auc([r['worst0'] for r in a],y)))
    for lo,hi,t in((-1,0,'all ours'),(0,.25,'under a quarter theirs'),(.25,2,'more')):
        q=[r for r in a if lo<r['lost']<=hi]
        if q: print('      ring %-23s %3d looks: hurt in %2d%%, %5.0f metal on average'%(t,len(q),100*np.mean([r['hurt']>=300 for r in q]),np.mean([r['hurt'] for r in q])))
