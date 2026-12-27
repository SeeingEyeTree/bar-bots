"""Game 17: the raids that were out at 10:00, their paths, and what fell beside them.   python .../two_raids_picture.py out.png <infolog> <result.json>"""
import sys,json,re,math; sys.path[:0]=['knowledge/learning/studies/data_2026-12-26_clock','knowledge/learning/studies/data_2026-12-26_fights']
import numpy as np, raids as R, paths as Q, clock_run as K
from PIL import Image, ImageDraw, ImageFont
U,B=R.load(sys.argv[2]); F=sorted(U); E=json.load(open(sys.argv[3],encoding='utf-8'))['bot_echo']['0']
rd={int(m[1]) for l in E for m in [re.search(r'lead (\d+) lost.*party$',l.strip())] if m}; at=lambda f:min(F,key=lambda q:abs(q-f)); T=lambda f:'%d:%02d'%(f//1800,f//30%60)
f=at(18000); P=U[f][0]; N=[u for u in rd if u in P and P[u][2]<6000]; Z=[u for u in rd if u in P and P[u][2]>=6000]
ft=lambda q:ImageFont.truetype('arial.ttf',q); X0,X1,Z0,Z1=1000,11900,1900,9900; k=1400/(X1-X0); W,H=1400,int((Z1-Z0)*k); PP=lambda x,z:((x-X0)*k,(z-Z0)*k+40)
im=Image.new('RGB',(W,H+76),'#454541'); D=ImageDraw.Draw(im); D.rectangle((0,0,W,38),fill='#222222'); D.rectangle((0,H+40,W,H+76),fill='#222222')
def lab(x,y,t,c,q=20): D.text((x,y),t,fill=c,font=ft(q),stroke_width=3,stroke_fill='black')
for b in B.values():
    if b[0]<=f<b[1]: x,y=PP(b[4],b[5]); D.rectangle((x-2,y-2,x+2,y+2),fill='#7f97d8' if b[2]==0 else '#c08a84')
n=[0,0]; mm=[0,0]
for b in B.values():
    if b[2]==1 and 16200<=b[1]<=20100:
        g=at(b[1]-45); c=[u for u,v in U[g][0].items() if Q.tank(v[0]) and math.hypot(v[1]-b[4],v[2]-b[5])<=450]
        if c and 2*sum(u in rd for u in c)>=len(c): x,y=PP(b[4],b[5]); D.line((x-6,y-6,x+6,y+6),fill='white',width=3); D.line((x-6,y+6,x+6,y-6),fill='white',width=3); i=b[5]>=6000; n[i]+=1; mm[i]+=b[6]
for side,c in((1,'#e8261b'),(0,'#4da3ff')):
    for u,v in U[f][side].items():
        if Q.tank(v[0]): x,y=PP(v[1],v[2]); r=4+K.ms(v[0])/110; D.polygon([(x,y-r),(x+r,y),(x,y+r),(x-r,y)],fill='#ffd23b' if u in N or u in Z else c,outline='black')
for us,t0,nm,o in((N,16650,'north',(-250,-150)),(Z,15660,'south',(-420,70))):
    L=[(g,*Q.med([U[g][0][u] for u in us if u in U[g][0]]),sum(u in U[g][0] for u in us)) for g in F if t0<=g<=20000 and sum(u in U[g][0] for u in us)>=2]
    pt=[PP(q[1],q[2]) for q in L]; D.line(pt,fill='#ffd23b',width=4,joint='curve'); last=-1e9; used=[]
    for (g,_,_,m),(x,y) in zip(L,pt):
        if g-last>=450:
            last=g; D.ellipse((x-6,y-6,x+6,y+6),fill='#ffd23b',outline='black')
            if all(math.hypot(x-a,y-b)>42 for a,b in used): used.append((x,y)); lab(x+9,y-25,'%s (%d)'%(T(g),m),'#fff2b0',17)
    x,y=PP(P[us[0]][1],P[us[0]][2]); print(nm,len(us),L[0],L[-1])
lab(8,6,'Game 17 at 10:00: two raids in their eco at the same time (Blitz bot on the right)','white',23)
D.text((8,H+46),'yellow: raiders and their path, time (tanks left)   blue: ours   red: theirs, all at 10:00   white cross: their building that fell beside a raid, 9:00-11:10',fill='#dddddd',font=ft(19)); im.save(sys.argv[1]); print('north, south fell',n,mm)
