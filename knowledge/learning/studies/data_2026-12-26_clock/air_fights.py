"""When was the air fighting?  aircraft lost by each side per 15 s, and where the most of them fell.   python .../air_fights.py <infolog> ..."""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from air_games import *
for p in sys.argv[1:]:
    U,B=R.load(p); fs=sorted(U); L=[]
    for a,b in zip(fs,fs[1:]):
        for t in(0,1):
            for u,v in U[a][t].items():
                if v[0] in AIR and u not in U[b][t]: L.append((b,t,v[0],float(v[1]),float(v[2])))
    H=collections.defaultdict(list)
    for q in L: H[q[0]//450].append(q)
    print(p.split('/')[-2])
    for k,q in sorted(H.items(),key=lambda z:-len(z[1]))[:9]:
        x,z=np.median([w[3] for w in q]),np.median([w[4] for w in q]); c=[collections.Counter(w[2].replace('cor','') for w in q if w[1]==t) for t in(0,1)]
        print('  %d:%02d  lost %s | %s   mostly at %.0f,%.0f'%(k*15//60,k*15%60,dict(c[0]),dict(c[1]),x,z))
