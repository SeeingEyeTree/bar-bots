"""Numbers for the value map (#355).   python .../value_tune.py <folder with fog*/>
GROW   every minute from 4:00, each side: the eco (value_weights price) it adds in the next 60 s, by 384 cell; which rule says where (overlap of the two shares, 1 = perfect); and how much, against its mex income and all it has
WRECK  every 30 s, places where tanks of both stand within 900: metal of the smaller side within 1,200, against the wreck metal that is added there in the next 60 s
SHARE  what a side has, by kind (percent), and what lies in wrecks"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from value_facts import *
import worth as WO, hold_new_fights as HN
VW,CAT=WO.VW,WO.CAT; C_=384; N=32; val=lambda n:VW.get(n,H.M(n))
def cells(L):
    A=np.zeros((N,N))
    for x,z,v in L: A[min(N-1,max(0,int(x//C_))),min(N-1,max(0,int(z//C_)))]+=v
    return A
def box(A,r=1):
    P_=np.pad(A,r); return sum(P_[r+i:r+i+N,r+j:r+j+N] for i in range(-r,r+1) for j in range(-r,r+1))
def one(p):
    U,B=R.load(p); fs=sorted(U); g=[]; w=[]; sh=[]; W={}
    for l in open(p,errors='replace'):
        i=l.find('[PW]')
        if i>=0: q=l[i+5:].split(' ',1); W[int(q[0])]={tuple(map(int,c.split(':')[:2])):int(c.split(':')[2]) for c in (q[1].strip().split(';') if len(q)>1 else []) if c}
    E=[[b for b in B.values() if b[2]==s and CAT.get(b[3])=='eco' or b[2]==s and b[3] in('cornanotc','armnanotc')] for s in(0,1)]
    for f in range(7200,int(fs[-1])-1800,1800):
        if f not in U: continue
        for s in(0,1):
            old=[b for b in E[s] if b[0]<=f<b[1]]; new=[b for b in E[s] if f<b[0]<=f+1800 and b[1]-b[0]>=450]; pre=[b for b in old if b[0]>f-1800]
            if len(old)<15 or len(new)<5: continue
            n=cells([(b[4],b[5],val(b[3])) for b in new]); k=cells([(b[4],b[5],1) for b in old]); con=cells([(v[1],v[2],1) for v in U[f][s].values() if v[0] in R.BLD]); rec=cells([(b[4],b[5],1) for b in pre]); has=box(k)>0
            free=np.maximum(0,1-k/12.); T={'even over all with eco beside':has*1.,'free room':has*free,'empty ones only':has*(k<3),'eco beside x free room':box(k)*free,'free x new beside':has*free*(box(rec)+.3),'free x cons beside':has*free*(box(con)+.3),'free x both':has*free*(box(rec)+.3)*(box(con)+.3),'new beside':box(rec)+.01*has}
            q=n/n.sum(); ov=[float(np.minimum(q,t/max(1e-9,t.sum())).sum()) for t in T.values()]
            tot={}
            for b in B.values():
                if b[2]==s and b[0]<=f<b[1]: c=CAT.get(b[3],'other'); c='lab' if b[3] in R.LAB else 'nano' if 'nanotc' in b[3] else c; tot[c]=tot.get(c,0)+val(b[3])
            for v in U[f][s].values(): c='con' if v[0] in R.BLD else CAT.get(v[0],'army'); tot[c]=tot.get(c,0)+(25000 if v[0]=='corcom' else val(v[0]))
            inc=sum(2.4 if b[3]=='cormex' else 9.6 if b[3]=='cormoho' else 0 for b in old); allv=sum(tot.values())
            g.append((f/1800,n.sum(),inc,allv,k.max(),*ov)); sh.append((f/1800,allv,*[tot.get(c,0) for c in('eco','nano','lab','con','commander','army','defence','other')],sum(W.get(f,{}).values()),int(sum(1 for v in U[f][s].values() if v[0] in R.BLD))))
    for f in range(9000,int(fs[-1])-1800,900):
        if f not in U or f not in W or f+1800 not in W: continue
        t=[{u:v for u,v in U[f][s].items() if Q.tank(v[0])} for s in(0,1)]
        if not t[0] or not t[1]: continue
        for x,z in HN.meet(*t):
            m=[sum(H.M(v[0]) for v in q.values() if HN.inr(v,x,z,1200)) for q in t]; lay=lambda h:sum(a for (i,j),a in W[h].items() if math.hypot(i*400+200-x,j*400+200-z)<=1200); dead=sum(H.M(v[0]) for s in(0,1) for u,v in t[s].items() if HN.inr(v,x,z,1200) and u not in U.get(f+1800,({},{}))[s])
            w.append((f/1800,min(m),max(m),lay(f),lay(f+1800),dead))
    return g,w,sh
NAMES=['even over all with eco beside','free room','empty ones only','eco beside x free room','free x new beside','free x cons beside','free x both','new beside']
if __name__=='__main__':
    with ProcessPoolExecutor(6) as ex: Z=list(ex.map(one,games(sys.argv[1])))
    g,w,sh=[np.array([r for z in Z for r in z[i]],float) for i in range(3)]
    print('GROW, %d side-minutes; overlap with where it went:'%len(g),'  '.join('%s %.2f'%(n,g[:,5+i].mean()) for i,n in enumerate(NAMES)),' most in a cell: median %.0f'%np.median(g[:,4]))
    for a,b in((4,6),(6,8),(8,10),(10,12),(12,16)): q=g[(g[:,0]>=a)&(g[:,0]<b)]; print('  min %d-%d: adds a minute %.0f = %.2f x 60 s of mex income (middle half %.2f-%.2f) = %.0f%% of all it has'%(a,b,q[:,1].mean(),np.median(q[:,1]/(60*q[:,2])),*np.percentile(q[:,1]/(60*q[:,2]),[25,75]),100*np.median(q[:,1]/q[:,3])))
    d=np.maximum(0,w[:,4]-w[:,3]); print('WRECK, %d places: added in 60 s / metal of the smaller side: sum %.2f; dead / smaller side %.2f; wreck a dead metal %.2f'%(len(w),d.sum()/w[:,1].sum(),w[:,5].sum()/w[:,1].sum(),d.sum()/w[:,5].sum()))
    for a,b in((0,500),(500,1500),(1500,4000),(4000,1e9)):
        q=(w[:,1]>=a)&(w[:,1]<b); print('   smaller side %5.0f-%.0f: n %d, wrecks added %.0f = %.2f of it; even-ish (under 2:1) %.2f'%(a,b,q.sum(),d[q].mean(),d[q].sum()/w[q,1].sum(),(lambda z:d[z].sum()/max(1,w[z,1].sum()))(q&(w[:,2]<2*w[:,1]))))
    for a,b in((4,6),(6,8),(8,10),(10,12),(12,16)): q=sh[(sh[:,0]>=a)&(sh[:,0]<b)]; m=q[:,1].mean(); print('SHARE min %d-%d: a side has %.0fk:'%(a,b,m/1000),'  '.join('%s %.0f%%'%(n,100*q[:,2+i].mean()/m) for i,n in enumerate(('eco','nano','lab','con','commander','army','defence','other'))),' wrecks %.1f%%, cons %.0f = %.2f%% each'%(100*q[:,10].mean()/m,q[:,11].mean(),100*(q[:,5]/np.maximum(1,q[:,11])/q[:,1]).mean()))
