"""Do raids go to the EDGE of their eco, and does it pay?  (user 2026-12-26: "the best raid targets are always just the edges of where the enemy eco is")   python .../edges.py <trips.json> ...
Known buildings at the moment the raid left.  Two ideas of edge, each as a share of their buildings that are LESS so (1 = the outermost, .5 = chance):
  gap   the widest empty angle round a building, looking at their other buildings within 1500     far   distance to their nearest known lab (no lab known: to the middle of all)
Place of a raid = the median of its first 20 s; its buildings = those within 900."""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, worth as W, paths as Q
def edge(pic):
    b=np.array([(x,z) for x,z,n in pic['bld'] if W.isecon(n)],float); lab=np.array(pic['lab'],float) if pic['lab'] else np.median(b,0)[None]
    gap=[]
    for p in b:
        d=b-p; r=np.hypot(*d.T); a=np.sort(np.arctan2(d[:,1],d[:,0])[(r>60)&(r<=1500)]); gap.append(2*math.pi if len(a)<2 else max(np.diff(a).max(),a[0]+2*math.pi-a[-1]))
    far=np.min(np.hypot(b[:,None,0]-lab[None,:,0],b[:,None,1]-lab[None,:,1]),1); pc=lambda v:np.array([((v<q).sum()+.5*(v==q).sum())/len(v) for q in v])
    return b,pc(np.array(gap)),pc(far)
def rows(files):
    o=[]
    for p in files:
        for r in json.load(open(p)):
            if sum(W.isecon(b[2]) for b in r['pic']['bld'])<8: continue
            w=[(x,z) for h,x,z,n in r['way'] if r['f0']<=h<=r['f0']+600]
            if not w: continue
            x,z=np.median(np.array(w),0); b,g,f=edge(r['pic']); n=np.hypot(b[:,0]-x,b[:,1]-z)<=900
            if n.any(): o.append(dict(who=r['name'][0]+str(r['side']),name=r['name'],t=r['f0']/1800,gap=float(g[n].mean()),far=float(f[n].mean()),kv=r['kv'],m=r['m'],lost=r['lost'],comp=r['comp']))
    return o
if __name__=='__main__':
    o=rows(sys.argv[1:]); say=lambda nm,a:print('  %-20s %3d raids | outermost third by gap %3d%%, by distance %3d%% (chance 33%%) | middle gap %.2f far %.2f'%(nm,len(a),100*np.mean([q['gap']>=2/3 for q in a]),100*np.mean([q['far']>=2/3 for q in a]),np.median([q['gap'] for q in a]),np.median([q['far'] for q in a])))
    for who,nm in(('u0','the user'),('v0','v5 side 0'),('u1','their opponents'),('v1','opponents of v5'),('n0','new games side 0'),('n1','new games side 1')):
        a=[q for q in o if q['who']==who]
        if a: say(nm,a)
    say('all',o)
    print('what the raid got, killed / own metal (middle), share that killed its own price, share of units lost (mean):')
    for k in('gap','far'):
        for lo,hi,nm in((0,1/3,'inside'),(1/3,2/3,'between'),(2/3,1.01,'edge')):
            for tag,ok in(('all',lambda q:True),('user',lambda q:q['who']=='u0')):
                a=[q for q in o if lo<=q[k]<hi and ok(q)]
                if a: print('  by %s %-8s %-5s %3d raids: %.2f  %3d%%  lost %3d%%'%(k,nm,tag,len(a),np.median([q['kv']/q['m'] for q in a]),100*np.mean([q['kv']>=q['m'] for q in a]),100*np.mean([q['lost'] for q in a])))
