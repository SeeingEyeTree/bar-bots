"""Which recorded games have a lot of air?  aircraft in the air by type, both sides, each 2 minutes.   python .../air_games.py <folder with fog*/> [name part]"""
import sys,os; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from know import *
from concurrent.futures import ProcessPoolExecutor
AIR=('corbw','corveng','corvamp','corshad','corhurc','corape','cortitan','corcrw','corcrwh','corawac','armfig','armhawk','armthund','armpnix','armkam','armbrawl','armblade','armlance','armstil','armliche','corseah')
AA=('cormist','corcrash','corsent','corban','corrl','cormadsam','corerad','corflak','armsam','armjeth','armyork','armrl','armcir','armflak','armferret')
def one(p):
    U,B=R.load(p); o=[]
    for f in sorted(U):
        if f%1800==0 and f>=10800:
            c=[collections.Counter(v[0] for v in U[f][t].values() if v[0] in AIR) for t in(0,1)]; a=[sum(v[0] in AA for v in U[f][t].values()) for t in(0,1)]
            o.append((f//1800,c,a))
    return os.path.basename(os.path.dirname(p)),o,max(U)/1800
if __name__=='__main__':
    G=[p for p in games(sys.argv[1]) if len(sys.argv)<3 or sys.argv[2] in p]
    with ProcessPoolExecutor(5) as ex: Z=list(ex.map(one,G))
    Z.sort(key=lambda z:-max([sum(c[0].values())+sum(c[1].values()) for _,c,_ in z[1]] or [0]))
    for n,o,e in Z:
        print('%s  ends %.1f'%(n,e))
        for m,c,a in o:
            if m%2==0: print('  %2d:00  %s | %s   AA %d | %d'%(m,*(' '.join('%s %d'%(k.replace('cor',''),v) for k,v in q.most_common()) or '-' for q in c),*a))
