"""Maps of who has army value left if both sides commit there (hold.py).  green = ours, red = theirs, stronger = more left; grey = about even; numbers = metal left in thousands, every third cell.
python .../hold_picture.py <old recordings> <new recordings> -> maps/control_*.png"""
import sys,os,math
H_=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,H_)
import numpy as np, clock_run as K, raids as R, paths as Q, hold as HD
from PIL import Image, ImageDraw, ImageFont
J=[(1,'u_UPG','v UPG','11:36'),(1,'u_UPG','v UPG','12:28'),(1,'u_mirror','mirror','11:42'),(1,'u_NEEDS','v NEEDS','10:35'),(1,'u_BLZ3','third Blitz game','10:25'),(2,'n_OPAL2','v _Opal_','11:00')]
def go(j):
    r,n,t,m=j; K.FOG=sys.argv[r]; U,B=R.load(os.path.join(K.FOG,n,'infolog.txt')); f=min(U,key=lambda q:abs(q-(int(m[:2])*60+int(m[3:]))*30)); pic=K.play(n,0,{},ask={f:lambda c,f,U,B,lua:Q.ask(c,U,f,0)})[0]
    own,nn=HD.mine(U,B,f,0); X,Z=Q.CX.ravel(),Q.CZ.ravel(); Bal,A=HD.balance(pic,own,nn,X,Z,dict(HD.H0,H=80)); b,a,ar=(q.reshape(Q.N,Q.N) for q in HD.after(Bal,A)); far=ar>60; b=np.where(far,0,b); lr=np.log((a+300)/(np.maximum(0,a-b)+300))
    PX=1100; k=PX/12288; top=44; im=Image.new('RGB',(PX,PX+top+52),'#222'); d=ImageDraw.Draw(im); T=lambda x,z:(x*k,z*k+top); font=lambda s:ImageFont.truetype('arial.ttf',s)
    for i in range(Q.N):
        for c in range(Q.N):
            s=float(np.clip(lr[i,c]/1.1,-1,1)); col=tuple(int(62+(q-62)*abs(s)) for q in((56,150,56) if s>0 else (150,52,48))) if not far[i,c] else (40,40,40); d.rectangle((*T(i*Q.CELL,c*Q.CELL),*T((i+1)*Q.CELL,(c+1)*Q.CELL)),fill=col)
    def sq(x,z,r,c,o=None): p,q=T(x,z); d.rectangle((p-r,q-r,p+r,q+r),fill=c,outline=o)
    for q in B.values():
        if q[0]<=f<q[1]: e=q[2]!=0; sq(q[4],q[5],8 if q[3] in R.LAB else 4 if q[3]=='cornanotc' else 2,('#4a6fe0','#ff4a3c')[e] if q[3] in R.LAB else ('#9db1f5','#ffb0a8')[e] if q[3]=='cornanotc' else ('#23398a','#6e1510')[e],'black' if q[3] in R.LAB else None)
    for s_ in(0,1):
        for v in U[f][s_].values():
            if Q.tank(v[0]):
                p,q=T(v[1],v[2]); z=4+HD.M(v[0])/110
                (d.polygon if v[0] in Q.ASSAULT else (lambda pts,**kw:d.ellipse((p-z,q-z,p+z,q+z),**kw)))([(p,q-z),(p+z,q),(p,q+z),(p-z,q)],fill=('#6f92ff','#ff5a4c')[s_],outline='white' if s_==0 else 'black')
    for i in range(1,Q.N,3):
        for c in range(1,Q.N,3):
            if far[i,c]: continue
            v=b[i,c]/1000; p,q=T((i+.5)*Q.CELL,(c+.5)*Q.CELL); d.text((p-13,q-8),'%+.0f'%v,font=font(16),fill='white',stroke_width=2,stroke_fill='#222')
    tot=[sum(HD.M(v[0]) for v in U[f][s_].values() if Q.tank(v[0]))/1000 for s_ in(0,1)]
    d.text((12,8),'%s %s: CONTROL: who has army left 20 s after we get there   (army %.0fk v %.0fk)'%(t,m,*tot),font=font(22),fill='white')
    d.text((10,PX+top+6),'green: ours left, red: theirs left, grey: about even, black: not there in 60 s; number = thousand metal left',font=font(17),fill='#ddd'); d.text((10,PX+top+29),'diamonds: units that can dive, circles: Banishers, Lashers, Pounders (never counted within 800 of their labs)   big squares: labs, light: nanos',font=font(14),fill='#aaa')
    im.save(os.path.join(H_,'maps','control_%s_%s.png'%(n,m.replace(':','-')))); lab=np.array([[min([math.hypot(x-u,z-w) for u,w in pic['nano']] or [9e9]) for z in Q.XS] for x in Q.XS])<600; im.save(os.path.join(H_,'maps','control_%s_%s.png'%(n,m.replace(':','-'))))
    import path_picture as PP; rp=os.path.join(H_,'maps','_raid_%s.png'%n); PP.main(n,m,6144,6144,99999,30,rp,dict(Q.P0,PUSH=1300.),0,'RAID ground, '+t,'assault',None,True); q=Image.open(rp).convert('RGB'); two=Image.new('RGB',(PX*2+16,im.height),'#222'); two.paste(im,(0,0)); two.paste(q,(PX+16,0)); two.save(os.path.join(H_,'maps','two_%s_%s.png'%(n,m.replace(':','-')))); q.close(); os.remove(rp)
    print(n,m,'ours ahead on %d%% of the map, on %d%% of their lab ground'%(100*(b>0).mean(),100*(b[lab]>0).mean() if lab.any() else 0))
if __name__=='__main__':
    from concurrent.futures import ProcessPoolExecutor
    with ProcessPoolExecutor(3) as ex: list(ex.map(go,J))
