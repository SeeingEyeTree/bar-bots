"""Facts for a value map (#355, user 2026-12-27: what areas matter most to fight over).   python .../value_facts.py <folder with fog*/>
NEXT    each new eco building / nano (stood 15 s+): how far from the nearest of its side's eco that stood 60 s before
STAND   a minute: metal of the other side's tanks standing within 1,300 of a side's eco edge / of the side's own there, and the eco buildings that side adds in the next minute per 100 it has, and loses
WRECKS  metal in wrecks at a time: how much, in how many heaps, where (0 = one base, 1 = the other), and how much is gone 60 s later"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from know import *
import math, hold as H
ECO={'cormex','cormoho','corwin','corfus','corafus','cornanotc','corsolar','coradvsol','armmex','armwin','armnanotc','armmoho','armsolar','armfus','cormakr','cormmkr'}
def one(p):
    U,B=R.load(p); fs=sorted(U); E=[[b for b in B.values() if b[2]==s and b[3] in ECO and b[1]-b[0]>=450] for s in(0,1)]; nx=[]; st=[]; wr=[]; W={}
    home=[(float(np.median([b[4] for b in B.values() if b[2]==s and b[0]<7200])),float(np.median([b[5] for b in B.values() if b[2]==s and b[0]<7200]))) for s in(0,1)]; pos=lambda x,z:(lambda a,b:a/(a+b))(math.hypot(x-home[0][0],z-home[0][1]),math.hypot(x-home[1][0],z-home[1][1]))
    for l in open(p,errors='replace'):
        i=l.find('[PW]')
        if i>=0:
            q=l[i+5:].split(' ',1); W[int(q[0])]={tuple(map(int,c.split(':')[:2])):int(c.split(':')[2]) for c in (q[1].strip().split(';') if len(q)>1 else []) if c}
    for s in(0,1):
        a=np.array([(b[0],b[1],b[4],b[5]) for b in E[s]],float)
        for f in range(7200,int(fs[-1])-1800,1800):
            old=a[(a[:,0]<=f)&(a[:,1]>f)]; new=a[(a[:,0]>f)&(a[:,0]<=f+1800)]
            if len(old)<10: continue
            for q in new: nx.append((f/1800,np.hypot(old[:,2]-q[2],old[:,3]-q[3]).min()))
            if f not in U: continue
            T=[[(v[1],v[2],H.M(v[0])) for v in U[f][t].values() if Q.tank(v[0])] for t in(s,1-s)]; n=[sum(m for x,z,m in L if np.hypot(old[:,2]-x,old[:,3]-z).min()<=1300) for L in T]; al=[sum(m for *_,m in L) for L in T]
            st.append((f/1800,n[0],n[1],al[0],al[1],len(old),len(new),((old[:,1]<=f+1800)).sum()))
    for f in sorted(W):
        if f<7200 or f%1800 or f+1800 not in W: continue
        w=W[f]; big=[(c,m) for c,m in w.items() if m>=300]; wr.append((f/1800,sum(w.values()),len(big),max(w.values() or [0]),sum(m for c,m in w.items() if .35<pos(c[0]*400+200,c[1]*400+200)<.65),sum(max(0,m-W[f+1800].get(c,0)) for c,m in w.items())))
    return nx,st,wr
if __name__=='__main__':
    with ProcessPoolExecutor(6) as ex: Z=list(ex.map(one,games(sys.argv[1])))
    nx,st,wr=[np.array([r for z in Z for r in z[i]],float) for i in range(3)]
    for a,b in((4,8),(8,12),(12,99)):
        q=nx[(nx[:,0]>=a)&(nx[:,0]<b),1]; print('NEXT min %d-%d: %d new; within 300 of the old eco %.0f%%, 300-700 %.0f%%, 700-1300 %.0f%%, further %.0f%%'%(a,b,len(q),*[100*((q>=l)&(q<h)).mean() for l,h in((0,300),(300,700),(700,1300),(1300,1e9))]))
    m,own,foe,ao,af,no,nw,ls=st.T
    for a,b in((4,8),(8,12),(12,16)):
        for t,r0,r1 in(('none of theirs near',-1,.0001),('up to half of ours',.0001,.5),('half to 1.5x',.5,1.5),('over 1.5x',1.5,1e9)):
            r=foe/np.maximum(300,own); z=(m>=a)&(m<b)&(r>=r0)&(r<r1); tot=ao/np.maximum(1,af)
            if z.sum()>7: print('STAND min %2d-%2d enemy tanks within 1,300 of the eco: %-20s %3d side-minutes: adds %.0f per 100, loses %.0f;  our army / theirs over the map %.2f'%(a,b,t,z.sum(),100*nw[z].sum()/no[z].sum(),100*ls[z].sum()/no[z].sum(),np.median(tot[z])))
    for a,b in((4,8),(8,12),(12,16)): q=wr[(wr[:,0]>=a)&(wr[:,0]<b)]; print('WRECKS min %d-%d: %.0f metal lying (most %.0f), heaps of 300+ %.1f, biggest %.0f, in the middle %.0f%%, gone a minute later %.0f%%'%(a,b,q[:,1].mean(),q[:,1].max(),q[:,2].mean(),q[:,3].mean(),100*q[:,4].sum()/q[:,1].sum(),100*q[:,5].sum()/q[:,1].sum()))
