"""front_split.py as a picture (game 15): python .../front_split_picture.py <folder with fog15/> m:ss out.png   (FC_KIND=armflash)"""
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from front_split import *
import front_control as FC, front_control_picture as fp
S=sys.argv[1]; p=f'{S}/fog15/m_game15/infolog.txt'; U,B=R.load(p); f=FC.FR(U,sys.argv[2]); m=moment(U,B,f)
C=posts(m,B,f)
s=sum(q[2] for q in m['front']); b,at=best(m,s,72,2,C); print(b-m['free'],at,leak(m,m['front'])-m['free'])
# the same units on the two posts
fu=[u for u,v in U[f][0].items() if Q.tank(v[0]) and near(m['core'],v[1],v[2])>RING]; fu.sort(key=lambda u:U[f][0][u][2]); at.sort(key=lambda c:c[1]); h=0; a0=U[f][0]; a1=dict(a0)
import copy; o=R.load
for u in fu:
    k=0 if h<s/2 else 1; i=int(h/300)%12; h+=K.ms(a0[u][0]); a1[u]=(a0[u][0],at[k][0]+(i%4)*110-160,at[k][1]+(i//4)*110-110)
V=({f:(a1,U[f][1])},B)
U2,_=o(p); R.load=lambda q:(V if q=='split' else (U,B)) 
fp.draw(sys.argv[3],[f'Bot, game 15: as it stood|{p}|{sys.argv[2]}',f'The same tanks, in two halves (paper)|split|{sys.argv[2]}'])
