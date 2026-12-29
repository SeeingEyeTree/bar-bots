"""Every 3 s, 6:00-12:00: Shurikens within 1500 of the biggest contact, of those owned."""
import sys,json,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import games as GM
if '--game' in sys.argv:
    ARGS=sys.argv[sys.argv.index('--game')+1:]
    import sys,math,json
    import raids as R, numpy as np
    U,B=R.load(ARGS[0]); F=sorted(U); NO=R.NO; out=[]
    P=lambda f,t,ok:[(u,v[1],v[2],R.cost(v[0])) for u,v in U[f][t].items() if ok(v[0])]
    tank=lambda n:n not in NO and n!='corfav'
    # every 3 s from 6:00: the biggest contact = our tanks within 700 of one of theirs; how many of our Shurikens are within 1500 of it
    for f in F:
        if not 10800<=f<=21600: continue
        for t in(0,1):
            a,b,s=P(f,t,tank),P(f,1-t,tank),P(f,t,lambda n:n=='corbw')
            if len(s)<6 or not a or not b: continue
            A=np.array([q[1:] for q in a],float); E=np.array([q[1:] for q in b],float); d=np.hypot(A[:,None,0]-E[None,:,0],A[:,None,1]-E[None,:,1]); c=d.min(1)<700
            if A[c,2].sum()<800: continue
            # the densest point of contact
            k=A[c]; w=[k[np.hypot(k[:,0]-x,k[:,1]-z)<900,2].sum() for x,z,_ in k]; x,z,_=k[int(np.argmax(w))]
            if max(w)<800: continue
            ds=np.array([math.hypot(q[1]-x,q[2]-z) for q in s]); out.append([t,len(s),int((ds<1500).sum()),float(np.median(ds))])
    print(json.dumps([ARGS[1],out]))
else:
    DATA=GM.each(__file__,[n for n in GM.GAMES if n[2:] not in('BLZ3','BLZ1','BLZ2','UPG1') or n[0]=='v' and n!='v_UPG1'])
    import sys,json,numpy as np
    for n,o in sorted(DATA):
        a=np.array(o,float).reshape(-1,4)
        for t in(0,1):
            q=a[a[:,0]==t]; 
            if len(q): print('%-9s %s looks %3d | Shurikens owned %4.1f, within 1500 of the biggest fight %4.1f (%2d%%) | none there %2d%% of looks | median %4d away'%(n,('side 0','side 1')[t],len(q),q[:,1].mean(),q[:,2].mean(),100*q[:,2].sum()/q[:,1].sum(),100*(q[:,2]==0).mean(),np.median(q[:,3])))
