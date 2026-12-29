"""A raid and who met it, as a map.  python .../defend_picture.py out.png "title|infolog|m:ss" ...   (side 0 defends; the moment the raid came within 1300 of the eco)
blue = our tanks 10 s before, with a line along the way each went in the next 40 s (white = it got within 700 of the raid); red = the raid, its way in the 30 s before; pale = the other tanks of theirs"""
import sys,os,math; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import clock_run as K, raids as R, paths as Q, hold as H, numpy as np
from PIL import Image, ImageDraw, ImageFont
W=900; ft=lambda n:ImageFont.truetype('arial.ttf',n); X0,X1,Z0,Z1=1200,9600,2600,10400; k=W/(X1-X0); HH=int((Z1-Z0)*k); A=sys.argv[2:]; im=Image.new('RGB',(W*len(A)+10*(len(A)-1),HH+76),'#222222'); d=ImageDraw.Draw(im)
for i,a in enumerate(A):
    t,p,ts=a.split('|'); U,B=R.load(p); F=sorted(U); m,s=ts.split(':'); near=lambda f:min(F,key=lambda q:abs(q-f)); f=near((int(m)*60+int(s))*30); ox=i*(W+10); oy=40; P=lambda x,z:(ox+(x-X0)*k,oy+(z-Z0)*k)
    pan=Image.new('RGB',(W,HH),'#454541'); D2=ImageDraw.Draw(pan); PP=lambda x,z:((x-X0)*k,(z-Z0)*k)
    eco=[(q[4],q[5]) for q in B.values() if q[2]==0 and q[0]<=f<q[1]]; en={u:v for u,v in U[f][1].items() if Q.tank(v[0])}
    raid=max((g for g in R.groups(en) if min(math.hypot(Q.med([en[u] for u in g])[0]-x,Q.med([en[u] for u in g])[1]-z) for x,z in eco)<=1400),key=len)
    for q in B.values():
        if q[0]<=f<q[1]: x,y=PP(q[4],q[5]); D2.rectangle((x-2,y-2,x+2,y+2),fill='#7f97d8' if q[2]==0 else '#c98a84')
    look=[g for g in F if f-300<=g<=f+1200]; back=[g for g in F if f-900<=g<=f]
    for u in raid:
        w=[PP(U[g][1][u][1],U[g][1][u][2]) for g in back if u in U[g][1]]
        if len(w)>1: D2.line(w,fill='#ff8a80',width=2)
    for u,v in en.items():
        x,y=PP(v[1],v[2]); r=4+H.M(v[0])/110; D2.polygon([(x,y-r),(x+r,y),(x,y+r),(x-r,y)],fill='#e8261b' if u in raid else '#a8655f',outline='black')
    f0=look[0]
    for u,v in U[f0][0].items():
        if not Q.tank(v[0]): continue
        tr=[(g,U[g][0][u]) for g in look if u in U[g][0]]; met=any(math.hypot(U[g][1][e][1]-w[1],U[g][1][e][2]-w[2])<=700 for g,w in tr if g>=f for e in raid if e in U[g][1]); w=[PP(q[1],q[2]) for _,q in tr]
        if len(w)>1: D2.line(w,fill='#ffffff' if met else '#5f86ff',width=4 if met else 2)
        x,y=PP(v[1],v[2]); r=4+H.M(v[0])/110; D2.polygon([(x,y-r),(x+r,y),(x,y+r),(x-r,y)],fill='#2f55e8',outline='white')
    im.paste(pan,(ox,oy)); d.text((ox+8,8),t,fill='white',font=ft(22))
d.text((8,HH+46),'red: the raid and its way in    blue: our tanks 10 s before    white line: went to the raid    blue line: went elsewhere (40 s)',fill='#dddddd',font=ft(18)); im.save(sys.argv[1])
