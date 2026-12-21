import json, sys
from collections import defaultdict
rows=[json.loads(l)["field"] for fn in sys.argv[1:] for l in open(fn) if '"field"' in l]
d=defaultdict(list); ex=defaultdict(lambda: defaultdict(float)); n=defaultdict(int)
for f in rows:
    a,b=f["pol"].split(" v ")
    if a==b: d[a+"(mirror)"].append(f["a"]["score"]-f["b"]["score"]); continue
    X,xs,rs=(b,"b","a") if a=="rec" else (a,"a","b")
    d[X].append(f[xs]["score"]-f[rs]["score"])
    for k in ("army","bank","reclaimed","rezzed","rez_built","rez_lost"): ex[X][k]+=f[xs][k]; ex[X]["rec_"+k]+=f[rs][k]
    n[X]+=1
    al=f[xs]["alive"]; ex[X]["pound_alive"]+=al.get("cormart",0); ex[X]["spam_alive"]+=al.get("armflea",0)+al.get("corak",0)
    bb=f[xs]["bought_by"]; ex[X]["pound_bought"]+=bb.get("cormart",0); ex[X]["spam_bought"]+=bb.get("armflea",0)+bb.get("corak",0)
    ex[X]["wreck_left"]+=f["wreck_left"]
for k,v in sorted(d.items(), key=lambda kv: sum(kv[1])/len(kv[1])):
    e={kk:round(vv/max(1,n[k])) for kk,vv in ex[k].items()}
    print(f"{k:14} n{len(v)} X-rec {sum(v)/len(v):7.0f} each {[round(x) for x in v]}\n     {e}")
