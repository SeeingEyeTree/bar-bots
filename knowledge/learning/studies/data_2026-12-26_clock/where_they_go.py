"""What an enemy ground unit really does while nobody sees it: how it moved before (own speed over 3 s, its group's), and where it is 10 / 20 / 30 s after.  Fits: a push of its own motion, a pull to their base /
to our nearest army / to their nearest other units, each game predicted from the others.  python where_they_go.py"""
import sys,os,math,collections as C
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import clock_run as K, raids as R
def rows(a):
    n,s=a; p=os.path.join(K.FOG,n,'infolog.txt'); U,B=R.load(p); ev=K.rows(p,s); e=1-s; H=C.defaultdict(list); prev=set(); out=[]; F=sorted(U)
    hb=[b for b in B.values() if b[2]==e and b[0]<1800] or [b for b in B.values() if b[2]==e and b[0]<5400]; base=np.mean([(b[4],b[5]) for b in hb],0)
    P=lambda f,t:{u:(v[1],v[2]) for u,v in U[f][t].items() if v[0] not in R.NO and v[0]!='corfav'} if f in U else {}
    lost={}
    for f in sorted(ev):
        now={}
        for k,r in ev[f]:
            if k=='S':
                for q in r.split(';'):
                    if q: u,nm,x,z,h=q.split(':'); now[int(u)]=(float(x),float(z)); H[int(u)].append((f,float(x),float(z)))
        for u in list(lost):
            if u in now: del lost[u]
        for u in prev-set(now): lost[u]=f-30
        for u,f0 in lost.items():
            w=(f-f0)//30
            if w not in(10,11,12,20,21,22,30,31,32) or f%90 or f0<5400: continue
            tr=P(f,e)
            if u not in tr or len(H[u])<4: continue
            h=[q for q in H[u] if q[0]>=f0-90]; 
            if len(h)<3: continue
            dt=(h[-1][0]-h[0][0])/30; x,z=h[-1][1:]; v=((x-h[0][1])/dt,(z-h[0][2])/dt); f1=f0-f0%90; en=P(f1,e); us=P(f1,s)
            m=[q for k,q in en.items() if k!=u and math.hypot(q[0]-x,q[1]-z)<500 and k in H and H[k][-1][0]>=f0]; g=np.mean(m,0) if m else (x,z)
            uu=np.array(list(us.values()) or [(x,z)]); near=uu[np.argmin(np.hypot(uu[:,0]-x,uu[:,1]-z))]; q=lambda c:np.array([c[0]-x,c[1]-z])/max(1,math.hypot(c[0]-x,c[1]-z))
            out.append([w//10*10,*v,*q(base),*q(near),tr[u][0]-x,tr[u][1]-z,math.hypot(near[0]-x,near[1]-z),len(m),K.ST.get(U[f][e][u][0],{}).get('speed') or 60])
        prev=set(now)
    return out
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    J=[(n,s) for n in K.NAMES if os.path.exists(os.path.join(K.FOG,n,'infolog.txt')) and os.path.getsize(os.path.join(K.FOG,n,'infolog.txt'))>3e6 for s in(0,1)]
    with ProcessPoolExecutor(5) as ex: D=list(ex.map(rows,J))
    print([(j,len(d)) for j,d in zip(J,D)])
    A=np.array([[i//2]+r for i,d in enumerate(D) for r in d],float)
    for w in(10,20,30):
        a=A[A[:,1]==w]; v,b,n,d=a[:,2:4],a[:,4:6],a[:,6:8],a[:,8:10]; sp=np.hypot(*v.T); real=np.hypot(*d.T)
        al=lambda q:(d*q).sum(1)
        print('%d s: n %d | moving %.0f/s before; went %.0f (median), along its heading %.0f (median), to its base %+.0f, to our nearest %+.0f'%(w,len(a),np.median(sp),np.median(real),np.median(al(v/np.maximum(1,sp)[:,None])),np.median(al(b)),np.median(al(n))))
        for nm,fs in(('own motion',[v]),('+ base',[v,b]),('+ our nearest',[v,n]),('all',[v,b,n])):
            err=np.zeros(len(a)); W=[]
            for g in set(a[:,0]):
                t=a[:,0]!=g; t=t if t.any() else ~t; X=np.vstack([np.column_stack([q[:,k] for q in fs]) for k in(0,1)]); Y=np.concatenate([d[:,0],d[:,1]]); T=np.concatenate([t,t]); c=np.zeros(X.shape[1])
                for _ in range(20): r=np.abs(Y[T]-X[T]@c)+50; c=np.linalg.lstsq(X[T]/np.sqrt(r)[:,None],Y[T]/np.sqrt(r),rcond=None)[0]     # least absolute error
                E=X@c; k=a[:,0]==g; m=len(a); err[k]=np.hypot(d[k,0]-E[:m][k],d[k,1]-E[m:][k]); W.append(c)
            print('   %-14s off by %4.0f median, %4.0f mean (last seen %4.0f, %4.0f) | weights %s'%(nm,np.median(err),err.mean(),np.median(real),real.mean(),np.round(np.mean(W,0),1)))
