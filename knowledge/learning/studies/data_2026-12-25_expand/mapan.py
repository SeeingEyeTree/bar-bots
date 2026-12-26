import re,sys,math,collections as C
AIR={'corbw','corveng','corvamp','corape','corsent','corshad','corhurc','corfink','corawac'}
for path in sys.argv[1:]:
    MO=C.defaultdict(list);MK=[];XE={0:{},1:{}};XD=[]
    for l in open(path,errors='replace'):
        if '[MO]' in l:
            a=l.split('[MO] ')[1].split(' ',2)
            MO[int(a[0]),int(a[1])]+=[(p[0],int(p[1]),int(p[2])) for p in (q.split(':') for q in a[2].strip().split(';'))]
        elif '[MK]' in l:
            a=l.split('[MK] ')[1].split(); MK.append((int(a[0]),int(a[1]),a[2],float(a[3]),float(a[4]),float(a[5]),a[6]=='1',a[7],a[8],float(a[9])))
        elif '[XE]' in l: a=l.split('[XE] ')[1].split(); XE[int(a[1])][int(a[0])]=list(map(float,a[2:]))
        elif '[XD]' in l: a=l.split('[XD] ')[1].split(); XD.append((int(a[0]),int(a[1]),a[3],int(a[4]),int(a[5])))
    print('\n=====',path.split('/')[-2])
    B=((3058,6431),(9230,5857)); print('min | inc0 inc1 | ground units of side0: n, on the far side %, separate places (>=2 units, 900 apart), nearest place to their base | side1 same | bld killed by 0 (metal, unfinished) / by 1 | cons killed by 0/1')
    for m in range(3,15):
        f=m*1800
        if f not in XE[0]: continue
        r=[]
        for t in(0,1):
            far=[];pl=[];nd=[];n=0;k=0
            for g in range(f-1800+90,f+1,90):
                u=[p for p in MO.get((g,t),[]) if p[0] not in AIR]
                if not u: continue
                k+=1; n+=len(u); e=B[1-t]; h=B[t]
                far.append(sum(math.dist(p[1:],e)<math.dist(p[1:],h) for p in u)/len(u)*100)
                c=[]
                for p in u:
                    if math.dist(p[1:],e)>math.dist(p[1:],h): continue
                    for q in c:
                        if math.dist(p[1:],q[0])<900: q[1]+=1;break
                    else: c.append([p[1:],1])
                pl.append(sum(q[1]>=2 for q in c)); nd.append(min(math.dist(p[1:],e) for p in u))
            k=max(1,k); r.append(f"{n/k:4.0f} {sum(far)/k:3.0f}% {sum(pl)/k:.1f} {sum(nd)/k:5.0f}")
        w=[x for x in MK if f-1800<x[0]<=f and x[6] and x[8]!=str(x[1]) and x[8]!='nil' or f-1800<x[0]<=f and x[6] and x[8]=='nil' and False]
        b=[[sum(x[5] for x in w if x[1]==1-t),sum(x[9]<1 for x in w if x[1]==1-t),sum(1 for x in w if x[1]==1-t)] for t in(0,1)]
        cs=[sum(1 for x in XD if f-1800<x[0]<=f and x[1]==1-t) for t in(0,1)]
        print(f"{m:2d} | {XE[0][f][5]:4.0f} {XE[1][f][5]:4.0f} | {r[0]} | {r[1]} | {b[0][2]} ({b[0][0]:.0f}, {b[0][1]}) / {b[1][2]} ({b[1][0]:.0f}, {b[1][1]}) | {cs[0]}/{cs[1]}")
    for t in(0,1):
        v=[x for x in MK if x[1]==1-t and x[6] and x[8]==str(t) and x[0]<11*1800]
        print(' buildings side',t,'killed to 11:00:',len(v),C.Counter(x[2] for x in v).most_common(8),'by',C.Counter(x[7] for x in v).most_common(6))
        z=C.Counter((int(x[3]//1000),int(x[4]//1000)) for x in v); print('   where (x,z in 1000s):',z.most_common(8))
