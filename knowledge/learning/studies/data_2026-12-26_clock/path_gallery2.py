"""The maps the user asked for next: the mirror group further down its way, UPG 11:36 for the main army and for all groups.  python .../path_gallery2.py <recordings>"""
import sys,os
H=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H)
from concurrent.futures import ProcessPoolExecutor
J=[('u_mirror','mirror, the same Brutes','11:42',10423,3729,1100,40,('corban',),'11:22',False,''),('u_mirror','mirror, the same Brutes','12:00',10423,3729,1100,40,('corban',),'11:22',False,''),('u_mirror','mirror, the same Brutes','12:12',10423,3729,1100,40,('corban',),'11:22',False,''),
   ('u_UPG','v UPG, the main army','11:36',6000,6300,1300,60,(),None,False,'_main'),('u_UPG','v UPG, all groups, each spot by the best of them','11:36',0,0,0,60,(),None,True,'_all')]
def go(j):
    import clock_run as K, paths as Q, path_picture as PP
    K.FOG=sys.argv[1]; n,t,m,x,z,rad,secs,skip,since,ev,tag=j
    PP.main(n,m,x,z,rad,secs,os.path.join(H,'maps','path_%s_%s%s.png'%(n,m.replace(':','-'),tag)),dict(Q.P0),0,t,skip,since,ev)
if __name__=='__main__':
    with ProcessPoolExecutor(3) as ex: list(ex.map(go,J))
