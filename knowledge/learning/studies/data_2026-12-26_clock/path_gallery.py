"""Six more maps like maps/path_u_UPG_12-28.png (user 2026-12-26: "I really like the look of it").  python .../path_gallery.py <old recordings> <new recordings>"""
import sys,os
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
from concurrent.futures import ProcessPoolExecutor
OLD,NEW=(sys.argv[1:3]+['',''])[:2]
J=[(OLD,'u_UPG','v UPG, the small party in the south','11:36',8530,9301,900,75,()),(OLD,'u_mirror','mirror','11:22',10423,3729,1100,75,('corban',)),(OLD,'u_NEEDS','v NEEDS','10:35',8002,5337,1200,60,('corban',)),
   (OLD,'u_BLZ2','second Blitz game, the ten in the middle','7:07',None,None,1200,60,()),(OLD,'u_BLZ3','third Blitz game, the main army','10:25',None,None,1200,60,()),(NEW,'n_OPAL2','v _Opal_','11:00',None,None,1200,60,())]
def go(j):
    import clock_run as K, raids as R, paths as Q, path_picture as PP, math
    root,n,t,m,x,z,rad,secs,skip=j; K.FOG=root
    if x is None:                                       # the biggest group in reach of theirs
        U,B=R.load(os.path.join(root,n,'infolog.txt')); f=min(U,key=lambda q:abs(q-(int(m.split(':')[0])*60+int(m.split(':')[1]))*30)); us={u:v for u,v in U[f][0].items() if Q.tank(v[0])}; g=max(R.groups(us),key=lambda g:sum(R.cost(us[u][0]) for u in g)); x,z=Q.med([us[u] for u in g])
    PP.main(n,m,x,z,rad,secs,os.path.join(H,'maps','path_%s_%s.png'%(n,m.replace(':','-'))),dict(Q.P0),0,t,skip)
if __name__=='__main__':
    with ProcessPoolExecutor(3) as ex: list(ex.map(go,J))
