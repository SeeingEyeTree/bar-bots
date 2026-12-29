"""One raid and the growth it stops (#355, user 2026-12-27: "if you stop enemy expanding the game is over even if you just killed a little bit").   python .../growth_case.py <infolog> <raided side> <from m:ss> <to m:ss>
every 30 s: eco (value_weights price) each side has / adds / loses, its cons, its income from mexes and wind"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from value_tune import *
INC=lambda n:{'cormex':2.4,'armmex':2.4,'cormoho':9.6,'armmoho':9.6,'corfus':1000/70,'corwin':.12,'armwin':.12}.get(n,0)
if __name__=='__main__':
    p,s=sys.argv[1],int(sys.argv[2]); m=lambda t:(int(t.split(':')[0])*60+int(t.split(':')[1]))*30; U,B=R.load(p); fs=sorted(U)
    E=[[b for b in B.values() if b[2]==t and CAT.get(b[3])=='eco'] for t in(0,1)]; print('side %d raided.  time | raided: eco, added, lost, cons, cons lost, metal/s | the other: the same'%s)
    for f in range(m(sys.argv[3]),m(sys.argv[4])+1,900):
        o=[]
        for t in(s,1-s):
            has=sum(val(b[3]) for b in E[t] if b[0]<=f<b[1]); add=sum(val(b[3]) for b in E[t] if f<b[0]<=f+900 and b[1]-b[0]>=450); lost=sum(val(b[3]) for b in E[t] if f<b[1]<=f+900 and b[1]-b[0]>=450); g=min(fs,key=lambda q:abs(q-f)); h=min(fs,key=lambda q:abs(q-f-900)); c={u for u,v in U[g][t].items() if v[0] in R.BLD}
            o.append('%6.0f +%5.0f -%5.0f  cons %2d -%2d  %4.0f m/s'%(has,add,lost,len(c),len(c-set(U[h][t])),sum(INC(b[3]) for b in E[t] if b[0]<=f<b[1])))
        print('%d:%02d | %s | %s'%(f//1800,f//30%60,*o))
