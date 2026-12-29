"""map_clock.lua in the engine (clockobs.lua rows) against clock_run.py's offline run of the same game: same units unseen, same places?  python engine_check.py <engine infolog> <game> ; also its cost"""
import sys,os,re,math
import numpy as np
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import clock_run as K
if __name__=='__main__':
    p,name=sys.argv[1:3]
    for side in(0,1):
        E={}; T=[]
        for l in open(p,errors='replace'):
            if '<T%d>'%side not in l: continue
            m=re.search(r'\[MC\] (\d+) (\S*)',l)
            if m:
                for a in m[2].split(';'):
                    if a: u,x,z,g=a.split(':'); E[int(m[1]),int(u)]=(float(x),float(z))
            m=re.search(r'\[MCT\] (\d+) step ([\d.]+) ms, doors ([\d.]+) ms, (\d+)',l)
            if m: T.append([float(v) for v in m.groups()])
        O={(f,u):(x,z) for f,u,x,z in K.unseen_at(name,side,sorted({f for f,_ in E}))}; b=set(E)&set(O); d=[math.dist(E[k],O[k]) for k in b]; T=np.array(T)
        print('side %d: placed unseen, engine %d, offline %d, both %d | apart: median %.0f, over 200: %d | step %.2f ms mean, %.2f worst 15 s | Doors %.2f ms mean, %.2f worst | tracked up to %d'%(side,len(E),len(O),len(b),np.median(d) if d else -1,sum(q>200 for q in d),T[:,1].mean(),T[:,1].max(),T[:,2].mean(),T[:,2].max(),T[:,3].max()))
