"""python study_pins.py: reads the saved games you played (study 2026-12-28_hexwar_dark_ground).
Your small groups away from your main group: was the ground dark (turn-back map), did they die, how many of theirs stayed on them?
main = the biggest cluster (links of 2 hexes).  small = another cluster with at most a third of the army, nearer their eco than ours.
on it = their units within 3 of the group and nearer to it than to our main."""
import json,sys,glob,numpy as np
from pathlib import Path
HERE=Path(__file__).resolve().parent; sys.path.insert(0,str(HERE))
import position as P
from core import HexWar,get_map
from routes import NEVER
def clusters(U,D):
    left,out=set(U),[]
    while left:
        g,todo=[],[left.pop()]
        while todo:
            x=todo.pop(); g.append(x)
            for y in [y for y in left if D[x,y]<=2]: left.discard(y); todo.append(y)
        out.append(g)
    return sorted(out,key=lambda g:-sum(U[t] for t in g))
def board(f,size):
    gm=HexWar(1,size); 
    for k in("units","hp","q","lab","lq","bhp","site"): getattr(gm,k)[:]=0
    for c in f["cells"]:
        s,t,u,hp,q,lab=c[:6]
        if u: gm.units[0,s,t]=u; gm.hp[0,s,t]=hp*820
        if lab: gm.set_lab(0,s,t,c[9] if len(c)>9 else 4)
        elif q: gm.set_growth(0,s,t,q)
    return gm
def main():
    ALL=[];rows=[]
    for fn in sorted(glob.glob(str(HERE/"games"/"*you_v*.json"))):
        d=json.load(open(fn)); m=get_map(d["size"]); D=m.D; F=d["frames"]; R=[]
        for i,f in enumerate(F):
            U=[{x[1]:x[2] for x in f["cells"] if x[0]==s and x[2]} for s in(0,1)]; E=[[x[1] for x in f["cells"] if x[0]==s and(x[4] or x[5])] for s in(0,1)]
            if len(U[0])<2 or not U[1] or not E[1]: continue
            C=clusters(U[0],D); A,B_=sum(U[0].values()),sum(U[1].values())
            gm=None
            for g in C[1:]:
                n=sum(U[0][t] for t in g); t=max(g,key=lambda x:U[0][x])
                if n>A/3 or D[t,E[1]].min()>=D[t,E[0]].min(): continue
                gm=gm or board(f,d["size"]); 
                k=sum(u for e,u in U[1].items() if D[e,g].min()<=3 and D[e,g].min()<D[e,C[0]].min())
                on=[(e,u) for e,u in U[1].items() if D[e,g].min()<=3 and D[e,g].min()<D[e,C[0]].min()]; w=sum(u for _,u in on)
                back=sum(u*min(D[e,C[0]].min(),D[e,E[0]].min()) for e,u in on)/w if w else -1; eco=min(D[x,y] for x in g for y in E[1]); adj=sum(u for e,u in U[1].items() if D[e,g].min()==1)
                tm=P.turn_map(gm,t,n,need=1.0); targets=[e for e in E[1]]; near=min(targets,key=lambda e:D[t,e]); ring=[x for x in range(m.T) if m.ok[x] and D[x,near]<=1]
                green=max(tm["spare"][0][ring])>=0
                gone=0
                if i+1<len(F):
                    nx={x[1]:x[2] for x in F[i+1]["cells"] if x[0]==0 and x[2]}; gone=max(0,n-sum(u for y,u in nx.items() if D[y,g].min()<=1))
                R.append((n,k,green,gone,A,B_,eco,back,adj,f['turn']))

        if R: ALL.append((d["foe"],np.array(R,float)))
    r=np.concatenate([x for _,x in ALL]); r=r[r[:,2]==0]
    h=r[r[:,1]>=r[:,0]]
    print(f"held at least itself: {len(h)} of {len(r)} dark group-turns; our group to their eco {h[:,6].mean():.1f} turns; their holders to our main or eco {h[:,7].mean():.1f} turns; holders further from use than we are {100*(h[:,7]>h[:,6]).mean():.0f}%")
    for nm,k in (("no enemy beside it",r[:,8]==0),("beside, not outnumbered",(r[:,8]>0)&(r[:,8]<=r[:,0])),("beside and outnumbered",r[:,8]>r[:,0])): print(nm,k.sum(),f"group-turns, lost {r[k,3].sum():.0f} of {r[k,0].sum():.0f}")
    for foe,x in ALL:
        if foe=="net-better2":
            print("v better2: small group out on",len(set(x[:,9])),"turns, from",x[:,9].min(),"to",x[:,9].max(),"size",x[:,0].mean(),"held",x[:,1].mean().round(1),"most",x[:,1].max(),"lost",x[:,3].sum()); print([(int(a[9]),int(a[0]),int(a[1])) for a in x])


if __name__ == "__main__":
    main()
