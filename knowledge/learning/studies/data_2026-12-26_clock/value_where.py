"""The value map on paper (#355).   python .../value_where.py <folder with fog*/>
A  which rule says where a side grows next, once value is spread over the ground round it (overlap, 1 = perfect), all that is known to its enemy = what stands there
B  fights that start 21 s later (no contact there now): among the tiles both sides can contest (metal there in 20 s within 1.5 : 1), the rank of the place by value (0.5 = chance, 1 = the most valuable), by how far value reaches
   and the same for the tile where the winner's tanks stand 60 s after a won fight"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from value_tune import *
X=(np.arange(N)+.5)*C_; CX,CZ=np.meshgrid(X,X,indexing='ij'); DD=np.hypot((np.arange(-N+1,N)*C_)[:,None],(np.arange(-N+1,N)*C_)[None,:])
def spread(A,r): 
    K_=np.maximum(0,1-DD/r); o=np.zeros((N,N))
    for i,j in zip(*np.nonzero(A)): o+=A[i,j]*K_[N-1-i:2*N-1-i,N-1-j:2*N-1-j]
    return o
RS=(1300,2600,3900,5200)
def one(p):
    U,B=R.load(p); fs=sorted(U); W={}; g=[]; b_=[]
    for l in open(p,errors='replace'):
        i=l.find('[PW]')
        if i>=0: q=l[i+5:].split(' ',1); W[int(q[0])]=[tuple(map(int,c.split(':'))) for c in (q[1].strip().split(';') if len(q)>1 else []) if c]
    isE=lambda n:CAT.get(n)=='eco' or 'nanotc' in n
    for f in range(7200,int(fs[-1])-1800,1800):
        if f not in U: continue
        for s in(0,1):
            old=[b for b in B.values() if b[2]==s and b[0]<=f<b[1] and isE(b[3])]; new=[b for b in B.values() if b[2]==s and isE(b[3]) and f<b[0]<=f+1800 and b[1]-b[0]>=450]
            if len(old)<15 or len(new)<5: continue
            n=cells([(q[4],q[5],val(q[3])) for q in new]); k=cells([(q[4],q[5],1) for q in old]); v=cells([(q[4],q[5],val(q[3])) for q in old]); con=cells([(q[1],q[2],1) for q in U[f][s].values() if q[0] in R.BLD]); rec=cells([(q[4],q[5],1) for q in old if q[0]>f-1800]); has=box(k)>0; fr=np.maximum(0,1-k/32.); edge=(box((k>0)*1.)<9)&has
            T=(v,has*1.,has*fr,edge*fr,edge*fr*(box(con)+.3),edge*fr*(box(rec)+.3),box(rec)*fr+.01*has,box(rec)*fr*(box(con)+.3)+.01*has); q=spread(n,1300); q/=q.sum(); o=[]
            for t in T: t=spread(t,1300); o.append(float(np.minimum(q,t/t.sum()).sum()))
            g.append(o)
    for f in fs:
        if f<9000 or f%450 or f+2520 not in U: continue
        t=[{u:v for u,v in U[f][s].items() if Q.tank(v[0])} for s in(0,1)]; l=[{u:v for u,v in U[f+630][s].items() if Q.tank(v[0])} for s in(0,1)]
        if not all(t) or not all(l): continue
        now=HN.meet(*t); new=[c for c in HN.meet(*l) if all(math.hypot(c[0]-a,c[1]-b)>1500 for a,b in now)]
        if not new: continue
        A=[H.arrive([(v[1],v[2],H.M(v[0]),Q.sp(v[0])) for v in q.values()],CX.ravel(),CZ.ravel(),H.H0)[4].reshape(N,N) for q in t]; ok=(np.abs(np.log((A[0]+300)/(A[1]+300)))<math.log(1.5))&(A[0]>=300)&(A[1]>=300)
        V=np.zeros((N,N))
        for s in(0,1):
            L=[(b[4],b[5],val(b[3])) for b in B.values() if b[2]==s and b[0]<=f<b[1] and (isE(b[3]) or b[3] in R.LAB)]+[(v[1],v[2],25000 if v[0]=='corcom' else val(v[0])) for v in U[f][s].values() if v[0] in R.BLD or v[0]=='corcom']; tot=sum(q[2] for q in L)+sum(H.M(v[0]) for v in t[s].values())
            old=[b for b in B.values() if b[2]==s and b[0]<=f<b[1] and isE(b[3])]; k=cells([(b[4],b[5],1) for b in old]); gr=((box((k>0)*1.)<9)&(box(k)>0))*np.maximum(0,1-k/32.); inc=sum(2.4 if b[3]=='cormex' else 9.6 if b[3]=='cormoho' else 0 for b in old)
            V+=(cells(L)+gr/max(1,gr.sum())*2.1*60*inc)/max(1,tot)*(1.25 if s==0 else 1)
            h=max([q for q in W if q<=f] or [0]); V+=cells([(i*400+200,j*400+200,m) for i,j,m in W.get(h,[])])/max(1,tot)
        M_=[spread(V,r) for r in RS]
        for x,z in new:
            i,j=min(N-1,int(x//C_)),min(N-1,int(z//C_)); z0=ok.copy(); z0[max(0,i-1):i+2,max(0,j-1):j+2]=True
            if ok.sum()<20 or not ok[max(0,i-1):i+2,max(0,j-1):j+2].any(): continue
            m=np.array([(np.hypot(CX-x,CZ-z)<=9e9)]); near=[min(np.hypot(CX-v[1],CZ-v[2]).min() for v in q.values()) for q in t]; b_.append((f/1800,*[float((q[ok]<q[i,j]).mean()+.5*(q[ok]==q[i,j]).mean()) for q in M_]))
    return os.path.basename(os.path.dirname(p)),g,b_
if __name__=='__main__':
    with ProcessPoolExecutor(7) as ex: Z=list(ex.map(one,games(sys.argv[1])))
    g=np.array([r for z in Z for r in z[1]]); print('A',len(g),'  '.join('%s %.2f'%(n,v) for n,v in zip(('what stands there','even beside eco','x free room','edge x room','edge x room x cons','edge x room x new','new x room','new x cons x room'),g.mean(0))))
    for nm,sel in(('all',lambda n:1),('user games',lambda n:n[0]=='u'),('others',lambda n:n[0]!='u')):
        b=np.array([r for z in Z if sel(z[0]) for r in z[2]]); print('B %-11s %d new fights; value reaches:'%(nm,len(b)),'  '.join('%d: middle rank %.2f, in the best third %.0f%%'%(r,np.median(b[:,1+i]),100*(b[:,1+i]>=2/3).mean()) for i,r in enumerate(RS)))
