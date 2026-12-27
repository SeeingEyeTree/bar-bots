"""The control map and the front map of one moment side by side, both by the bot's own ground_math.lua, all units known, side 0's view.   python .../control_v_front_picture.py out.png <infolog> <m:ss> <title>"""
import sys,os,math; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import places_test as P, raids as R, paths as Q, clock_run as K, hold as H
from PIL import Image, ImageDraw, ImageFont
U,B=R.load(sys.argv[2]); m,s=sys.argv[3].split(':'); f0=(int(m)*60+int(s))*30; f=min(U,key=lambda q:abs(q-f0)); T,G,GM,nop=P.T,P.G,P.GM,P.nop
bl=[q for q in B.values() if q[0]<=f<q[1]]; isn=lambda n:n.endswith('nanotc')
def tk(t): return [(v[1],v[2],float(K.ms(v[0])),float(H.M(v[0])),float(Q.sp(v[0])),v[0] in('corraid','corgator','armflash','correap')) for v in U[f][t].values() if Q.tank(v[0])]
own,mv=tk(0),tk(1); na=[[(q[4],q[5]) for q in bl if q[2]==t and isn(q[3])] for t in(0,1)]; lb=[(q[4],q[5]) for q in bl if q[2]==1 and q[3] in('corvp','coravp','armvp','armavp','corlab','armlab')]
pic=P.lua.table_from(dict(mv=T(mv),tw=T([]),nano=T(na[1]),labs=T(lb),inc=0)); eco=T([(q[4],q[5]) for q in bl if q[2]==0])
C=GM.Control(G,pic,T(own),T(na[0]),nop); F=GM.Front(G,pic,T(own),eco,nop)
ft=lambda q:ImageFont.truetype('arial.ttf',q); X0,X1,Z0,Z1=1000,11900,1900,9900; W=950; k=W/(X1-X0); HH=int((Z1-Z0)*k); PP=lambda x,z:((x-X0)*k,(z-Z0)*k); im=Image.new('RGB',(2*W+10,HH+76),'#222222'); d=ImageDraw.Draw(im); n=G.nz; S=GM.CELL; tal={}
for i,nm in enumerate(('control','front')):
    pan=Image.new('RGB',(W,HH),'#454541'); D=ImageDraw.Draw(pan,'RGBA')
    for c in range(1,G.n+1):
        x,z=(c-1)//n*S,(c-1)%n*S
        if nm=='control':
            v=C[c]; a=abs(v.tone); col=(0,0,0,90) if v.far else (40,200,40,int(40+110*a)) if v.tone>0 else (225,45,30,int(40+110*a))
        else: col={0:(80,95,185,110),1:(40,130,255,135),2:(215,60,45,85),3:(0,0,0,90)}[F.cells[c]]
        D.rectangle((*PP(x,z),*PP(x+S,z+S)),fill=col,outline=(0,0,0,40))
    for q in bl: x,y=PP(q[4],q[5]); D.rectangle((x-2,y-2,x+2,y+2),fill='#a9bcff' if q[2]==0 else '#e0a59f')
    if nm=='front':
        for w,l in F.leaks.items():
            p=[PP(q.x,q.z) for q in l.way.values()]; D.line(p,fill='#ffe23b',width=5); t='+%.0f s'%(l.t-F.free); x,y=p[-1]; D.text((x+8,y-10),t,fill='#ffe23b',font=ft(22),stroke_width=3,stroke_fill='black'); print('leak',w,l.t,'free',F.free)
    for L,col in((mv,'#e8261b'),(own,'#4da3ff')):
        for v in L: x,y=PP(v[0],v[1]); r=min(9,4+v[3]/110); D.polygon([(x,y-r),(x+r,y),(x,y+r),(x-r,y)],fill=col,outline='black')
    ox=i*(W+10); im.paste(pan,(ox,40)); d.text((ox+8,8),{'control':'CONTROL: if both send everything here, who has army left?','front':'FRONT: can our front get here before a raid of 8 does?'}[nm],fill='white',font=ft(23))
    d.text((ox+8,HH+47),{'control':'green: we do   red: they do   dark: we are not there within 60 s','front':'blue: yes, shut   red: no, the raid is first   yellow: their quickest ways in   dull blue: home'}[nm],fill='#dddddd',font=ft(18))
import collections; print(collections.Counter(F.cells[c] for c in range(1,G.n+1)),'control ours',sum(C[c].tone>0 for c in range(1,G.n+1)),'front',F.front,F.own,'raid',F.w,'ours by control, not shut',sum(C[c].tone>0 and F.cells[c]==2 for c in range(1,G.n+1)),'shut, not ours',sum(C[c].tone<0 and F.cells[c]==1 for c in range(1,G.n+1))); im.save(sys.argv[1])
