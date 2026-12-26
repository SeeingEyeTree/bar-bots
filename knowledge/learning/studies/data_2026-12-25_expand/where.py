import math,collections as C,sys
AIR={'corbw','corveng','corvamp','corape','corsent','corshad','corhurc','corfink','corawac'}
SKIP={'corcv','corck','corca','corcom','cornecro','coracv','corack'}
B=((3058,6431),(9230,5857))
for path in sys.argv[1:]:
    MO=C.defaultdict(list)
    for l in open(path,errors='replace'):
        if '[MO]' in l:
            a=l.split('[MO] ')[1].split(' ',2)
            MO[int(a[0]),int(a[1])]+=[(p[0],int(p[1]),int(p[2])) for p in (q.split(':') for q in a[2].strip().split(';'))]
    print(path,'\nmin | fighting ground units | middle third of the way / past it and >2500 from their base / <2500 of their base | mean distance ahead of midpoint (their side +) | theirs in the middle third')
    ax,az=B[1][0]-B[0][0],B[1][1]-B[0][1];L2=ax*ax+az*az
    def pr(u,): return ((u[1]-B[0][0])*ax+(u[2]-B[0][1])*az)/L2
    for m in range(5,13):
        c=C.Counter();k=0;s=0;n=0;ty=C.Counter()
        for g in range((m-1)*1800+90,m*1800+1,90):
            k+=1
            for u in MO.get((g,0),[]):
                if u[0] in AIR|SKIP: continue
                n+=1;t=pr(u)
                if math.dist(u[1:],B[1])<2500: c['near']+=1;ty[u[0]]+=1
                elif 1/3<=t<=2/3: c['mid']+=1
                elif t>2/3: c['far']+=1
                c['past']+=t>.5
            for u in MO.get((g,1),[]):
                if u[0] in AIR|SKIP: continue
                t=pr(u); c['emid']+=1/3<=t<=2/3 and math.dist(u[1:],B[1])>=2500
        print(f"{m-1}-{m} | {n/k:.0f} | {c['mid']/k:.0f} / {c['far']/k:.0f} / {c['near']/k:.0f} | past half {c['past']/k:.0f} | {c['emid']/k:.0f}", {a:round(b/k,1) for a,b in ty.most_common(4)})
