"""python together.py [from_s] [to_s] name=<infolog>[:side] ... : do units die in company or alone?  ([PU] rows, one look every 3 s; a unit gone from one look to the next died at its last place.)
For each ground fighting unit (scouts counted apart) that died with an enemy fighter within 500: friends and enemies (tanks / bots, no scouts) within R of it at that look, and how many of the friends
that are within 1500 were NOT there (still coming).  alone = 0-1 friends; outnumbered = more of them than of us, itself counted."""
import sys,math,collections as C
NO={'corcv','corck','corcom','cornecro','coracv','corack','cormlv','corca','coraca','corvalk','corfink','corawac','corbw','corveng','corvamp','corape','corshad','corhurc','corvrad','armcv','armck','armca','armcom','armrectr','armseer'}
SC={'corfav','armfav','armflea'}; R=450
def load(p):
    U=C.defaultdict(lambda:({},{}))
    for l in open(p,errors='replace'):
        i=l.find('[PU] ')
        if i<0: continue
        f,t,q=l[i+5:].split(' ',2)
        for a in q.strip().split(';'): u,n,x,z=a.split(':'); U[int(f)][int(t)][int(u)]=(n,int(x),int(z))
    return U
def side(U,s,a,b):
    fr=sorted(U); D=[]
    for f,g in zip(fr,fr[1:]):
        if not a*30<=f<b*30: continue
        for u,(n,x,z) in U[f][s].items():
            if u in U[g][s] or n in NO or n in SC: continue
            d=lambda v:math.hypot(v[1]-x,v[2]-z)
            fo=[d(v) for v in U[f][1-s].values() if v[0] not in NO and v[0] not in SC]; fr_=[d(v) for w,v in U[f][s].items() if w!=u and v[0] not in NO and v[0] not in SC]
            if not any(q<500 for q in fo): continue
            D.append((sum(q<R for q in fr_),sum(q<R for q in fo),sum(R<=q<1500 for q in fr_)))
    return D
if __name__=='__main__':
    A=sys.argv[1:]; a,b=float(A[0]),float(A[1]); T=C.defaultdict(list)
    print('%d:%02d-%d:%02d  tanks lost near an enemy tank'%(a//60,a%60,b//60,b%60)); 
    for q in A[2:]:
        n,_,p=q.partition('='); s=0
        if p[-2:] in(':0',':1'): s=int(p[-1]); p=p[:-2]
        U=load(p)
        for who,t in ((n.split('/')[0],s),(n.split('/')[1],1-s)):
            D=side(U,t,a,b); T[who]+=D; k=len(D)
            if k and '-q' not in n: print('  %-12s %3d  friends near %.1f, enemies near %.1f | alone %3d%%  outnumbered %3d%% | still coming %.1f'%(who,k,sum(d[0] for d in D)/k,sum(d[1] for d in D)/k,100*sum(d[0]<2 for d in D)/k,100*sum(d[1]>d[0]+1 for d in D)/k,sum(d[2] for d in D)/k))
    print('ALL')
    for w,D in T.items():
        k=max(1,len(D)); print('  %-12s %3d  friends near %.1f, enemies near %.1f | alone %3d%%  outnumbered %3d%% | still coming %.1f'%(w,len(D),sum(d[0] for d in D)/k,sum(d[1] for d in D)/k,100*sum(d[0]<2 for d in D)/k,100*sum(d[1]>d[0]+1 for d in D)/k,sum(d[2] for d in D)/k))
