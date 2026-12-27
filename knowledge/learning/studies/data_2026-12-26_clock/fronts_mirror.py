"""The user's mirror game (mir2), the three splits close up: the SAME tanks followed.  python .../fronts_mirror.py <infolog> <orderlog>"""
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from fronts_events import *
s=T(sys.argv[1]); H=s.track(5,13); O=orders(sys.argv[2]); K_=sorted(H,key=lambda k:H[k]['born']); at={chr(65+i):dict(H[k]['seq']) for i,k in enumerate(K_)}
def follow(us,m0,m1,step=15):
    r=[]
    for f in range(int(m0*1800),int(m1*1800)+1,step*30):
        f=s.at(f); t=s.tanks(f,0); L=[t[u] for u in us if u in t]
        if not L: break
        x,z=Q.med(L); a=near(s.core(f),x,z); b=near(s.core(f,1),x,z); r.append('%s %d@%.0f%%'%(tm(f),len(L),100*a/(a+b)))
    return ' '.join(r)
def near_foe(us,f,r=1500):
    t=s.tanks(f,0); L=[t[u] for u in us if u in t]; return sum(K.ms(v[0]) for v in s.tanks(f,1).values() if L and min(math.hypot(v[1]-w[1],v[2]-w[2]) for w in L)<=r)
f=s.at(15120); G=set().union(*[g for g in s.groups(s.at(15030)) if len(g)>8]); f1=s.at(15750); d=set(at['D'][f1]); print('8:21 group',len(G),'-> raid',len(d&G),'stay',len(G-d))
print('stay :',follow(G-d,8.25,10.25)); print('raid :',follow(d,8.25,10.25))
new=lambda a,b:[u for u,q in s.born.items() if a*1800<=q<b*1800]; print('made 7:30-8:30:',follow(new(7.5,8.5),8.25,10.25)); print('made 8:30-9:30:',follow(new(8.5,9.5),9,10.5))
print('A group of 5:45:',follow(at['A'][s.at(10350)],5.5,7.75))
for m in(8.0,8.25,8.5,8.75,9,9.25,9.5,9.75,10,10.25,10.5,10.75,11,11.25,11.5,11.75,12,12.25,12.5):
    f=s.at(m*1800); e=s.tanks(f,1); all_=sum(K.ms(v[0]) for v in e.values()); o=[]
    for k in 'CDEF':
        g=at[k].get(f)
        if g: i=s.state(f,g); o.append('%s %.0fk v %.0fk orders %d'%(k,i['w']/1000,i['foe']/1000,sum(abs(q[0]-f)<=225 and math.hypot(q[2]-i['x'],q[3]-i['z'])<=1200 for q in O)))
    print(tm(f),'theirs in all %.0fk, ours %.0fk'%(all_/1000,sum(K.ms(v[0]) for v in s.tanks(f,0).values())/1000),'| '+' | '.join(o))
