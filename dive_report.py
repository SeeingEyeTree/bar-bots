"""Do big-group dives pay?  python dive_report.py <log tag in %TEMP%, without .log> ...   (V=-v lists every dive; tracking_log #127)"""
# each dive (place kept till the next DIVES or 100 s): enemy buildings killed within 1000 of the place, all enemy value killed, our Gator/Brute losses; by path length
import re,os,sys,glob
T=os.environ['TEMP'].replace('\\','/'); rows=[]
import json
U=json.load(open('knowledge/combat/unit_stats.json')); U=U.get('units',U)
for t in sys.argv[1:]:
    D=[];K=[];S={}
    for l in open(f'{T}/{t}.log',errors='ignore'):
        m=re.search(r'\[f=(\d+)\] <T0> \[EP\] \S+ body DIVES at (\d+),(\d+): (\d+) buildings(.*?)worth (\d+), (\d+) known.*ours (\d+) \((\d+) units\), (\d+) away, army (\d+) v (\d+)',l)
        if m: D.append([int(m[1]),int(m[2]),int(m[3]),'COMM' in m[5],int(m[6]),int(m[10]),int(m[9]),int(m[11]),int(m[12])])
        m=re.search(r'\[SNAP\] u frame=(\d+) team=1 (.*)',l)
        if m:
            for u in m[2].strip().split(';'):
                u=u.split(',')
                if len(u)>3 and float(u[3])>=1 and U.get(u[0],{}).get('static'): S.setdefault(int(m[1]),set()).add((u[0],int(u[1]),int(u[2])))
        m=re.search(r'\[STATS\] destroyed frame=(\d+) team=(\d) def=(\w+) mv=([\d.]+) attacker_team=(-?\d)(.*)',l)
        if m:
            p=re.search(r' x=(-?\d+) z=(-?\d+)',m[6]) or re.search(r'pos=(-?\d+),(-?\d+)',m[6])
            K.append((int(m[1]),int(m[2]),m[3],float(m[4]),int(m[5]),p and int(p[1]),p and int(p[2])))
    K=list(dict.fromkeys(K))
    for i,d in enumerate(D):
        e=min(d[0]+3000,D[i+1][0] if i+1<len(D) else 1e9)
        a=[f for f in S if f<=d[0]]; b=[f for f in S if f>=e]
        at=0
        if a and b:
            near={u for u in S[max(a)] if (u[1]-d[1])**2+(u[2]-d[2])**2<900**2}
            at=sum(U[u[0]]['cost'] for u in near-S[min(b)])
        else: continue
        own=sum(k[3] for k in K if d[0]<=k[0]<e and k[1]==0 and k[2] in('corgator','corraid'))
        by=sum(k[3] for k in K if d[0]<=k[0]<e and k[1]==1 and k[4]==0)
        rows.append((t,d,(e-d[0])/30,at,own,by))
for lo,hi in((0,1500),(1500,2500),(2500,3500),(3500,9999)):
    R=[r for r in rows if lo<=r[1][5]<hi]
    if R: print('%4d-%4d: %2d dives, %.0f s each | aimed at %.1fk, killed there %.1fk, killed anywhere %.1fk | lost %.1fk'%(lo,hi,len(R),sum(r[2] for r in R)/len(R),sum(r[1][4] for r in R)/1e3,sum(r[3] for r in R)/1e3,sum(r[5] for r in R)/1e3,sum(r[4] for r in R)/1e3))
if '-v' in os.environ.get('V',''):
    for r in rows: print(r[0],'%d:%02d'%(r[1][0]//1800,r[1][0]//30%60),r[1][5],'away',r[1][4],'com' if r[1][3] else '','%.0fs'%r[2],'there %.1f any %.1f lost %.1f army %d v %d'%(r[3]/1e3,r[5]/1e3,r[4]/1e3,r[1][7],r[1][8]))
