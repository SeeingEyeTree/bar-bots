"""Assault units only, labs at what they can make when pushed (user 2026-12-26).  python .../path_gallery3.py <old recordings> <new recordings> -> maps/assault_*.png"""
import sys,os
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
from concurrent.futures import ProcessPoolExecutor
J=[(1,'u_UPG','v UPG, tanks of the main army','11:36',6000,6300,1300,60,None,False),(1,'u_UPG','v UPG, the Brutes round the top','12:28',6980,4695,700,75,None,False),(1,'u_NEEDS','v NEEDS, tanks','10:35',8002,5337,1200,60,None,False),
   (1,'u_mirror','mirror, Brutes','12:00',10423,3729,1100,40,'11:22',False),(1,'u_BLZ3','third Blitz game, tanks of the main army','10:25',6844,6487,1200,60,None,False),(2,'n_OPAL2','v _Opal_, tanks','11:00',4856,8313,1300,60,None,False)]
def go(j):
    import clock_run as K, paths as Q, path_picture as PP
    r,n,t,m,x,z,rad,secs,since,ev=j; K.FOG=sys.argv[r]
    PP.main(n,m,x,z,rad,secs,os.path.join(H,'maps','assault_%s_%s.png'%(n,m.replace(':','-'))),dict(Q.P0,PUSH=1300.),0,t,'assault',since,ev)
if __name__=='__main__':
    with ProcessPoolExecutor(3) as ex: list(ex.map(go,J))
