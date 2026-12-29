"""go_v_user.py, raid by raid over its whole way: how near it came to a named place, how much of their growth it passed within 1,000 (soft = away from working labs).   python .../go_v_user_ways.py"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from go_v_user import *
def g2(a):
    n,rows=a
    import lupa.luajit21 as LU
    lua=LU.LuaRuntime(); GM=lua.execute('return dofile("bar_framework/ground_math.lua")'); G=GM.Grid(12288,12288); o=[]
    for k,v in SET['bot'].items(): GM.R[k]=v
    U,B=R.load(S_+'fog2/'+n+'/infolog.txt')
    for r in rows:
        f=min(U,key=lambda q:abs(q-r['f'])); gr,A=aims(U,B,f,GM,lua,G); go=[(int(q.x),int(q.z)) for q in A.go.values()]
        gc=[(((c-1)//N+.5)*384,((c-1)%N+.5)*384,gr.cells[c].on.b,bool(gr.cells[c].on.hardb)) for c in range(1,N*N+1) if gr.cells[c].on.b>.004]
        w=[(x,z) for h,x,z,_ in r['way']]; t=[h for h,*_ in r['way']]
        d=[min((math.hypot(x-a,z-b) for a,b in go),default=9999) for x,z in w]; soft=sum(v for x,z,v,h in gc if not h and min(math.hypot(x-a,z-b) for a,b in w)<=1000); hard=sum(v for x,z,v,h in gc if h and min(math.hypot(x-a,z-b) for a,b in w)<=1000)
        o.append('%-8s %2d:%02d n%2d start %5d,%5d end %5d,%5d after %3ds entry %3ds | nearest to a named %4d | growth passed within 1000: soft %2.0f%% hard %2.0f%% | total soft %2.0f%% hard %2.0f%% | go %s'%(n,f//1800,f//30%60,r['n'],*w[0],*w[-1],(t[-1]-f)//30,(r['f0']-f)//30,min(d),100*soft,100*hard,100*sum(q[2] for q in gc if not q[3]),100*sum(q[2] for q in gc if q[3]),go))
    return o
if __name__=='__main__':
    by={}
    for r in json.load(open(S_+'fog2/trips3.json')):
        if r['name'][0]=='u' and r['side']==0 and sum(v for k,v in r['comp'].items() if k in('corgator','corraid','correap'))>=3: by.setdefault(r['name'],[]).append(r)
    with ProcessPoolExecutor(5) as ex: print('\n'.join(x for z in ex.map(g2,by.items()) for x in z))
