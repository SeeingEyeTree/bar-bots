import re,sys
from collections import defaultdict
for lab in ("win","loss"):
    rows=[l.split("[BS] ",1)[1].split() for l in open(f"{sys.argv[1]}/{lab}/infolog.txt",encoding="utf-8",errors="replace") if "[BS] " in l]
    A=[r for r in rows if r[0]=="A"]; S=[r for r in rows if r[0]=="S"]; W=[r for r in rows if r[0]=="W"]
    print("=====",lab, "A rows",len(A),"stuck episodes",len(S))
    # per minute averages per team
    agg=defaultdict(lambda: defaultdict(list))
    for r in A:
        f=int(r[1]); t=int(r[2]); m=f//1800
        vals=dict(n=int(r[3]),mv=float(r[4]),stuck=float(r[5]),fire=float(r[6]),inr=float(r[7]),idle=float(r[8]),nb=float(r[9]),wr=float(r[10]),spread=float(r[11]),core=float(r[12]),fwd=float(r[15]))
        for k,v in vals.items(): agg[(m,t)][k].append(v)
    print(" min | OUR BRUTES: n  move stuck fire inrange idle  nbrs wrecks spread core fwd | THEIR ARMY: n move fire inr idle fwd")
    for m in range(5,21):
        a=agg.get((m,0)); b=agg.get((m,1))
        if not a: continue
        av=lambda d,k: sum(d[k])/len(d[k])
        line=f" {m:3d} | {av(a,'n'):5.0f} {av(a,'mv'):5.2f} {av(a,'stuck'):5.2f} {av(a,'fire'):4.2f} {av(a,'inr'):6.2f} {av(a,'idle'):5.2f} {av(a,'nb'):5.1f} {av(a,'wr'):5.1f} {av(a,'spread'):6.0f} {av(a,'core'):4.2f} {av(a,'fwd'):4.2f}"
        if b: line+=f" | {av(b,'n'):4.0f} {av(b,'mv'):4.2f} {av(b,'fire'):4.2f} {av(b,'inr'):4.2f} {av(b,'idle'):4.2f} {1-av(b,'fwd'):4.2f}"
        print(line)
    sm=defaultdict(list)
    for r in S:
        if r[2]=="0": sm[int(r[1])//1800].append((int(r[5]),int(r[6])))
    print(" stuck episodes (ours) per minute: n, mean wrecks within 90, mean friends within 100:")
    print("  ", {m:(len(v), round(sum(x[0] for x in v)/len(v),1), round(sum(x[1] for x in v)/len(v),1)) for m,v in sorted(sm.items())})
    print(" wreck metal within 900 of the Brute centre:", [(int(r[1])//1800, int(float(r[2])), int(r[3])) for r in W if int(r[1])%3600==0])
