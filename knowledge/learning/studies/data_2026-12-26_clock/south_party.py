"""The story of the small party in the south (user's UPG game 10:51-14:15): its way, the 14 Incisors that followed it, who died where.  CLOCK_FOG=... python .../south_party.py -> maps/south_party_u_UPG.png"""
import sys,os,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R
from PIL import Image, ImageDraw, ImageFont
OURS=[3103,7391,21905,22840,2251,3635,8683,8232,10934]; CORE=[3103,7391,8683,8232,10934]; CH=[24379,18261,15146,16578,23916,26883,2109,20909,9224,24790,11158,24385,28281,28813]
U,B=R.load(os.path.join(K.FOG,'u_UPG','infolog.txt')); F=sorted(U); snap=lambda m,s:min(F,key=lambda q:abs(q-(m*60+s)*30)); last=lambda u,t:max(q for q in F if u in U[q][t]); tm=lambda f:'%d:%02d'%(f//1800,f//30%60)
X0,Z0,X1,Z1=5000,2300,12288,12288; k=1150/(X1-X0); top=44; H=int((Z1-Z0)*k); im=Image.new('RGB',(1150,H+top+54),'#222'); d=ImageDraw.Draw(im); d.rectangle((0,top,1150,top+H),fill='#454541'); P=lambda x,z:((x-X0)*k,(z-Z0)*k+top); font=lambda n:ImageFont.truetype('arial.ttf',n)
f=snap(12,0)
for q in B.values():
    if q[0]<=f<q[1]: a,b=P(q[4],q[5]); r=8 if q[3] in R.LAB else 4 if q[3]=='cornanotc' else 2; c=(('#4a6fe0','#7c97f0','#2c4596'),('#e03a30','#ff8a80','#96281f'))[q[2]][0 if q[3] in R.LAB else 1 if q[3]=='cornanotc' else 2]; d.rectangle((a-r,b-r,a+r,b+r),fill=c)
for t in(0,1):
    for u,v in U[f][t].items():
        if v[0] not in R.NO and v[0]!='corfav' and u not in OURS and u not in CH: a,b=P(v[1],v[2]); d.polygon([(a,b-5),(a+5,b),(a,b+5),(a-5,b)],fill=('#4a6fe0','#b0403a')[t],outline='black')
for u in CH:
    w=[P(*U[q][1][u][1:]) for q in F if snap(11,42)<=q<=snap(14,15) and u in U[q][1]]; d.line(w,fill='#ff9d3c',width=2)
W=[(q,np.median([U[q][0][u][1] for u in L]),np.median([U[q][0][u][2] for u in L])) for q in F if snap(10,51)<=q<=snap(14,15) for L in [[u for u in CORE if u in U[q][0]]] if L]; d.line([P(x,z) for _,x,z in W],fill='white',width=5)
def cross(u,t,c): q=last(u,t); a,b=P(*U[q][t][u][1:]); d.line((a-8,b-8,a+8,b+8),fill='black',width=7); d.line((a-8,b+8,a+8,b-8),fill='black',width=7); d.line((a-8,b-8,a+8,b+8),fill=c,width=4); d.line((a-8,b+8,a+8,b-8),fill=c,width=4)
for u in CH:
    if last(u,1)<snap(14,0): cross(u,1,'#ff9d3c')
for u in OURS: cross(u,0,'#7fb2ff')
for n,(m,s,t,dx,dz) in enumerate(((10,54,'10:54 leaves: 6 Incisors, 3 Brutes',-60,-34),(11,55,'11:55-12:06 kills the eco here',-330,26),(12,24,'12:24 five left, ten chasing',26,-6),(12,45,'12:45-13:06 most of them die here',-330,30),(13,42,'13:42 two left, nobody behind',-280,-10),(14,9,'14:11 kills a nano, meets 17 Brutes',-160,-46)),1):
    q=snap(m,s); x,z=next((x,z) for g,x,z in W if g==q); a,b=P(x,z); d.ellipse((a-13,b-13,a+13,b+13),fill='#ffd84a',outline='black',width=2); d.text((a-5,b-11),str(n),font=font(19),fill='black'); d.text((a+dx,b+dz),t,font=font(18),fill='#ffd84a',stroke_width=3,stroke_fill='black')
d.text((12,8),'UPG, 10:54-14:15: the small party in the south (buildings and armies as at 12:00)',font=font(23),fill='white')
d.text((10,top+H+6),'white: your party    orange: the 14 Incisors that came for it    orange X: one of them died    blue X: one of yours died',font=font(17),fill='#ddd'); d.text((10,top+H+29),'big squares: labs   light: nanos   small: eco   diamonds: the two armies',font=font(15),fill='#aaa'); im.save(os.path.join(os.path.dirname(os.path.abspath(__file__)),'maps','south_party_u_UPG.png'))
