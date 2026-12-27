"""Who holds the map, look by look, everything known (study 2026-12-26_map_control.md).   CLOCK_FOG=... python .../control_history.py --out f.json [--step s]
For both sides s: held(place) = if both commit there, s has more army 20 s after its first 300 metal arrives (hold.py after()).  Ground is split by its place between the two bases: p = d(own base)/(d(own)+d(their base)).
Row: f, army metal, G = share of the MIDDLE third (.33 < p < .67) each side holds, FRONT = how far along the straight line base to base each side holds without a break, where the army stands:
  back = share of the army metal that needs over 20 s to the front line (the furthest place it holds on the line), str = share within 12 s, and the best the army could do: Gb = the middle share if all of it stood together at that front point; units lost since the last look."""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H
XX,ZZ=Q.CX.ravel(),Q.CZ.ravel()
def side(U,B,f,s):
    own=[(v[1],v[2],H.M(v[0]),Q.sp(v[0])) for v in U[f][s].values() if Q.tank(v[0])]; b=[q for q in B.values() if q[2]==s and q[0]<=f<q[1]]; L=[(q[4],q[5]) for q in b if q[3] in R.LAB]
    nn=[(q[4],q[5]) for q in b if q[3]=='cornanotc' and any(math.hypot(q[4]-x,q[5]-z)<600 for x,z in L)]; tw=[(q[4],q[5],H.M(q[3]),K.ST[q[3]].get('range') or 0) for q in b if K.ST.get(q[3],{}).get('dps_g',0)>0 and not K.ST[q[3]].get('speed')]
    eco=[(q[4],q[5]) for q in b]; return own,nn,tw,eco
def grow(o,X,Z):
    a=H.arrive(o[0],X,Z,H.H0)+H.sent(o[1],X,Z,H.H0)
    for x,z,m,r in o[2]: a+=m*(np.hypot(X-x,Z-z)<=r+200)
    return a
def held(A,E): b,a,t=H.after(A-E,A); return np.where(np.isfinite(t),b,-1.),t
def one(a):
    name,step=a; U,B=R.load(os.path.join(K.FOG,name,'infolog.txt')); F=[f for f in sorted(U) if f>=5400]; F=[f for i,f in enumerate(F) if i==0 or f//(30*step)!=F[i-1]//(30*step)]; out=[]
    home=[]
    for s in(0,1):
        b=[q for q in B.values() if q[2]==s and q[0]<7200]; home.append((float(np.median([q[4] for q in b])),float(np.median([q[5] for q in b]))))
    d=[np.hypot(XX-x,ZZ-z) for x,z in home]; p=d[0]/(d[0]+d[1]); mid=(p>.33)&(p<.67); n=41; lx=np.linspace(home[0][0],home[1][0],n); lz=np.linspace(home[0][1],home[1][1],n); prev=None
    for f in F:
        o=[side(U,B,f,s) for s in(0,1)]
        if not o[0][0] or not o[1][0]: continue
        A=[grow(q,XX,ZZ) for q in o]; Lg=[grow(q,lx,lz) for q in o]; r=dict(n=name,f=f,home=home,army=[sum(u[2] for u in q[0]) for q in o],nano=[len(q[1]) for q in o],G=[],front=[],back=[],near=[],Gb=[],cen=[])
        for s in(0,1):
            h,_=held(A[s],A[1-s]); r['G'].append(float((h[mid]>0).mean())); l,_=held(Lg[s],Lg[1-s]); k=l>0; k=k if s==0 else k[::-1]; i=int(np.argmin(k)) if not k.all() else n; fr=max(0,i-1); r['front'].append(fr/(n-1)); q=fr if s==0 else n-1-fr
            own=np.array([u[:4] for u in o[s][0]],float); tt=np.maximum(0,np.hypot(own[:,0]-lx[q],own[:,1]-lz[q])-500)*1.15/own[:,3]; w=own[:,2]/own[:,2].sum(); r['back'].append(float(w[tt>20].sum())); r['near'].append(float(w[tt<=12].sum())); r['cen'].append([float((own[:,0]*w).sum()),float((own[:,1]*w).sum())])
            g=grow(([(lx[q],lz[q],u[2],u[3]) for u in o[s][0]],o[s][1],o[s][2]),XX,ZZ); h,_=held(g,A[1-s]); r['Gb'].append(float((h[mid]>0).mean()))
        gone=[0,0]
        if prev:
            for s in(0,1): gone[s]=sum(H.M(v[0]) for u,v in U[prev][s].items() if Q.tank(v[0]) and u not in U[f][s])
        ec=[sum(1 for q in B.values() if q[2]==s and prev and prev<=q[1]<f and q[1]-q[0]>450 and q[3] in('cormex','cormoho','corwin','corfus','cornanotc')) for s in(0,1)]
        r['lost']=gone; r['ecolost']=ec; out.append(r); prev=f
    return out
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    A=sys.argv; st=int(A[A.index('--step')+1]) if '--step' in A else 15; NM=[n for n in sorted(os.listdir(K.FOG)) if os.path.exists(os.path.join(K.FOG,n,'infolog.txt'))]
    with ProcessPoolExecutor(3) as ex: J=[r for q in ex.map(one,[(n,st) for n in NM]) for r in q]
    json.dump(J,open(A[A.index('--out')+1],'w')); print(len(NM),'games',len(J),'looks')
