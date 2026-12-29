"""What paths.py's trips say.  python .../paths_report.py <trips.json> [--grid] [--set KEEP=..,REACT=..,NANO=..,AIR=..]"""
import sys,os,json,math,itertools
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import paths as Q
def auc(s,y):
    s,y=np.asarray(s,float),np.asarray(y,bool); a,b=s[y],s[~y]
    return float(((a[:,None]>b[None]).sum()+.5*(a[:,None]==b[None]).sum())/max(1,len(a)*len(b)))
def look(r,P):
    sh=Q.shut_map(r['pic'],r['w'],P); arr,prev=Q.reach(sh,r['x'],r['z'],r['speed']); pre=[(h,x,z) for h,x,z,n in r['way'] if h<=r['f0']]; gx,gz=pre[-1][1:]; g=Q.ij(gx,gz)
    out=[(h,x,z) for h,x,z in pre if math.hypot(x-r['x'],z-r['z'])>900]; opened=[(h-r['f'])/30<sh[Q.ij(x,z)] for h,x,z in out]
    L=[math.hypot(x-r['x'],z-r['z']) for _,x,z in out]; rs=np.hypot(Q.CX-r['x'],Q.CZ-r['z']); ring=[float((sh[abs(rs-l)<300]>(h-r['f'])/30).mean()) for l,(h,_,_) in zip(L,out)]
    F=Q.field(r['pic'],r['w'],P); D=math.hypot(gx-r['x'],gz-r['z']); k=max(2,int(D/300)); ln=[(D*i/k/r['speed'],r['x']+(gx-r['x'])*i/k,r['z']+(gz-r['z'])*i/k) for i in range(k+1)]; far=lambda L:[q for q in L if math.hypot(q[1]-r['x'],q[2]-r['z'])>900 and math.hypot(q[1]-gx,q[2]-gz)>600]
    a2,p2,_=Q.quiet((np.full((Q.N,Q.N),1e9),)+F[1:],r['x'],r['z'],r['speed'],r['w']); qw=[(a2[Q.ij(x,z)],x,z) for x,z in Q.way(p2,g)] if np.isfinite(a2[g]) else []; ex=[Q.exposure(F,r['w'],far(q)) for q in([((h-r['f'])/30,x,z) for h,x,z in pre],ln,qw)]
    V,_,stay=Q.value(r['pic'],sh,arr,r['m']); eta=math.hypot(gx-r['x'],gz-r['z'])/r['speed']; b=np.unravel_index(np.argmax(V),V.shape)
    return dict(ex=ex,way=np.mean(opened) if opened else None,ring=np.mean(ring) if ring else None,line=Q.straight(sh,r['x'],r['z'],gx,gz,r['speed']) if out else None,stay=float(max(stay[max(0,g[0]-1):g[0]+2,max(0,g[1]-1):g[1]+2].max(),0)),
        flat=float(min(60,max(0,sh[g]-eta))),V=float(V[max(0,g[0]-1):g[0]+2,max(0,g[1]-1):g[1]+2].max()),best=float(V.max()),at=(Q.XS[b[0]],Q.XS[b[1]]),eta=eta,free=float(np.isfinite(arr).mean()),arr=arr,prev=prev,sh=sh)
def good(r): return r['kv']>r['lost']*r['m'] and r['kv']>0
def table(R,P,nm=''):
    L=[look(r,P) for r in R]; y=[good(r) for r in R]; out=[]
    for who,k in(('user/v5 side 0',[r['side']==0 for r in R]),('the other side',[r['side']==1 for r in R]),('all',[True]*len(R))):
        q=[(r,l) for r,l,j in zip(R,L,k) if j]; w=[l for r,l in q if l['way'] is not None and r['left']]
        if len(q)<8: continue
        yy=[good(r) for r,_ in q]; out.append('%-15s trips %3d | way open %3d%%, straight %3d%%, same distance anywhere %3d%% (left an army, n %d) | did well %2d%% | AUC stay %.2f straight %.2f value %.2f near %.2f'%(who,len(q),*[100*np.mean([l[h] for l in w]) if w else 0 for h in('way','line','ring')],len(w),100*np.mean(yy),*[auc([f(l) for _,l in q],yy) for f in(lambda l:l['stay'],lambda l:l['flat'],lambda l:l['V'],lambda l:-l['eta'])]))
    print(nm,{k:P[k] for k in('KEEP','REACT','NANO','AIR','PIN')}); print('\n'.join('  '+o for o in out))
    for who,s in(('side 0',0),('side 1',1)):
        e=np.array([l['ex'] for r,l in zip(R,L) if r['side']==s and r['left'] and None not in l['ex']],float); q=[(l,r) for r,l in zip(R,L) if r['side']==s]
        if len(e): print('  %s: who could meet them on the way / their strength: went %.2f, straight %.2f, quiet %.2f (means of %d trips); went under straight in %d%%'%(who,*e.mean(0),len(e),100*(e[:,0]<e[:,1]-.02).mean()))
        g2=[r['kv']>r['lost']*r['m'] and r['kv']>0 or r['drew']>=2*r['m'] for _,r in q]
        if q: print('  %s: killed more than it lost, or drew 2 x its metal: %d%% of %d | AUC of that: stay %.2f straight %.2f near %.2f'%(who,100*np.mean(g2),len(q),auc([l['stay'] for l,_ in q],g2),auc([l['flat'] for l,_ in q],g2),auc([-l['eta'] for l,_ in q],g2)))
    return L
def grid(R):
    import concurrent.futures as cf
    G=[dict(Q.P0,KEEP=k,REACT=a,NANO=n,AIR=s,PIN=q) for k,a,n,s,q in itertools.product((.7,1,1.5),(0,8),(0,7),(0,800),(0,.3,1))]
    with cf.ProcessPoolExecutor(4) as ex: S=list(ex.map(score,[R]*len(G),G))
    for s,P in sorted(zip(S,G),key=lambda q:-q[0][0]): print('stay AUC %.3f (side 0 %.3f) | way - ring %+.2f | way %.2f'%s,{k:P[k] for k in('KEEP','REACT','NANO','AIR','PIN')})
def score(R,P):
    L=[look(r,P) for r in R]; y=[good(r) for r in R]; w=[l for r,l in zip(R,L) if l['way'] is not None and r['left'] and r['side']==0]; s0=[i for i,r in enumerate(R) if r['side']==0]
    return auc([l['stay'] for l in L],y),auc([L[i]['stay'] for i in s0],[y[i] for i in s0]),float(np.mean([l['way']-l['ring'] for l in w])),float(np.mean([l['way'] for l in w]))
if __name__=='__main__':
    A=sys.argv[1:]; R=json.load(open(A[0])); P=dict(Q.P0)
    if '--set' in A: P.update({k:float(v) for k,v in(q.split('=') for q in A[A.index('--set')+1].split(','))})
    if '--grid' in A: grid(R)
    else:
        table(R,P)
        if any(r['name'][0]=='u' for r in R): table([r for r in R if r['name'][0]=='u'],P,'user games')
