"""The whole map at one moment: 1300 round our eco (white line), whose ground it is, main group / the rest / enemy tanks with where each was 10 s ago.   CLOCK_FOG=... python .../ring_picture.py <name> <side> <min:sec> <out.png> [title]"""
import sys,os,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H, control_history as CH
from intruders import ECO
from PIL import Image, ImageDraw, ImageFont
n,s,t,out=sys.argv[1:5]; s=int(s); a,b=t.split(':'); f0=(int(a)*60+int(b))*30; U,B=R.load(os.path.join(K.FOG,n,'infolog.txt')); FF=sorted(U); f=min(FF,key=lambda q:abs(q-f0)); fp=min(FF,key=lambda q:abs(q-f+300))
X,Z=CH.XX,CH.ZZ; A=[CH.grow(CH.side(U,B,f,k),X,Z) for k in(0,1)]; us,_=CH.held(A[s],A[1-s]); th,_=CH.held(A[1-s],A[s]); ids={u:v for u,v in U[f][s].items() if Q.tank(v[0])}; G=set(max(R.groups(ids),key=lambda q:sum(H.M(ids[u][0]) for u in q)))
b=np.array([(q[4],q[5]) for q in B.values() if q[2]==s and q[0]<=f<q[1] and ECO(q[3])],float); b=b[(np.hypot(b[:,None,0]-b[None,:,0],b[:,None,1]-b[None,:,1])<=1000).sum(1)>=5]
W=1100; k=W/12288; im=Image.new('RGB',(W,W+64),'white'); d=ImageDraw.Draw(im,'RGBA'); T=lambda q:ImageFont.truetype('arial.ttf',q); P=lambda x,z:(x*k,64+z*k); d.rectangle((0,64,W,64+W),fill=(120,118,108,255)); c=Q.CELL*k
for i in range(len(X)):
    g,h=us[i]>0,th[i]>0; col=(40,150,60,120) if g and not h else (190,40,30,110) if h and not g else (190,170,40,60) if g and h else None
    if col: x,y=P(X[i],Z[i]); d.rectangle((x-c/2,y-c/2,x+c/2,y+c/2),fill=col)
m=np.zeros((W,W),bool); yy,xx=np.mgrid[0:W,0:W]
for x,z in b[::max(1,len(b)//250)]: m|=(xx-x*k)**2+(yy-z*k)**2<=(1300*k)**2
e=m&~(np.roll(m,2,0)&np.roll(m,-2,0)&np.roll(m,2,1)&np.roll(m,-2,1)); im.paste((255,255,255),(0,64),Image.fromarray((e*255).astype('uint8'))); d=ImageDraw.Draw(im,'RGBA')
for q in B.values():
    if q[0]<=f<q[1]: x,y=P(q[4],q[5]); r=4 if q[3] in R.LAB else 1.5; d.rectangle((x-r,y-r,x+r,y+r),fill=(80,110,255,255) if q[2]==s else (255,80,60,255))
for w in(0,1):
    for u,q in U[f][w].items():
        if not Q.tank(q[0]): continue
        x,y=P(q[1],q[2]); col=((255,255,255,255) if u in G else (80,110,255,255)) if w==s else (255,70,50,255)
        if u in U[fp][w]: d.line((*P(U[fp][w][u][1],U[fp][w][u][2]),x,y),fill=col[:3]+(170,),width=2)
        d.ellipse((x-4.5,y-4.5,x+4.5,y+4.5),fill=col,outline=(0,0,0,255))
mm=lambda L:sum(H.M(v[0]) for v in L)/1000
d.text((8,6),sys.argv[5] if len(sys.argv)>5 else '%s %s'%(n,t),font=T(22),fill='black'); d.text((8,36),'white dots: our main group (%.0fk), blue: our other tanks (%.0fk), red: theirs (%.0fk); tails = last 10 s.  White line: 1300 round our eco.  Green ours, red theirs.'%(mm(ids[u] for u in G),mm(v for u,v in ids.items() if u not in G),mm(v for v in U[f][1-s].values() if Q.tank(v[0]))),font=T(14),fill='black'); im.save(out)
