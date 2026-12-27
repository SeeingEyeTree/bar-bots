"""Draws front_control.py's overlay: blue ground = the front gets there before a raid (8 raiders) does, red = the raid is there first, dark blue ring = 1300 round our eco, yellow = the soonest leaks and their cost"""
import math
from PIL import Image, ImageDraw, ImageFont
import front_control as C, raids as R, paths as Q, hold as H
W=900; ft=lambda n:ImageFont.truetype('arial.ttf',n)
def draw(out,A,win=(1200,11000,2000,11000),over=None):
    X0,X1,Z0,Z1=win; k=W/(X1-X0); HH=int((Z1-Z0)*k); cols=min(2,len(A)); rows=-(-len(A)//cols); im=Image.new('RGB',(W*cols+10*(cols-1),(HH+62)*rows+34),'#222222'); d=ImageDraw.Draw(im); PP=lambda x,z:((x-X0)*k,(z-Z0)*k)
    for i,a in enumerate(A):
        t,p,ts=a.split('|'); U,B=R.load(p); f=C.FR(U,ts); m=C.moment(U,B,f); pan=Image.new('RGB',(W,HH),'#454541'); D=ImageDraw.Draw(pan,'RGBA')
        for a_ in range(C.N):
            for b in range(C.N):
                x,z=a_*C.CELL,b*C.CELL
                if m['goal'][a_,b]: col=(70,90,170,110)
                elif not math.isfinite(m['a0'][a_,b]): col=(0,0,0,60)
                elif m['sh'][a_,b]<=m['a0'][a_,b]: col=(40,130,255,135)
                elif math.isfinite(m['a'][a_,b]): col=(215,60,45,75)
                else: col=(150,110,170,70)
                D.rectangle((*PP(x,z),*PP(x+C.CELL,z+C.CELL)),fill=col,outline=(0,0,0,40))
        for q in B.values():
            if q[0]<=f<q[1]: x,y=PP(q[4],q[5]); D.rectangle((x-2,y-2,x+2,y+2),fill='#a9bcff' if q[2]==0 else '#e0a59f')
        for s,(sec,w) in m['leaks'].items():
            w=[PP(*q) for q in w]; D.line(w,fill='#ffe23b',width=6); x,y=w[-1]; tx='%s: +%.0f s'%(s,sec-m['free']); D.ellipse((x-7,y-7,x+7,y+7),fill='#ffe23b'); x=min(max(x-60,4),W-150); D.rectangle((x-4,y+10,x+138,y+38),fill=(0,0,0,170)); D.text((x,y+11),tx,fill='#ffe23b',font=ft(22))
        fr={(q[0],q[1]) for q in m['front']}
        for side,col in((1,'#e8261b'),(0,'#2f55e8')):
            for v in U[f][side].values():
                if not Q.tank(v[0]): continue
                x,y=PP(v[1],v[2]); r=4+H.M(v[0])/110; o='white' if side==0 and (v[1],v[2]) in fr else 'black'; D.polygon([(x,y-r),(x+r,y),(x,y+r),(x-r,y)],fill=col if o=='white' or side else '#8a9be0',outline=o)
        ox,oy=(i%cols)*(W+10),(i//cols)*(HH+62)+58; im.paste(pan,(ox,oy)); d.text((ox+8,oy-54),t+', '+ts,fill='white',font=ft(24))
        lk='no way round: shut' if m['soon'] is None else 'quickest leak costs them %.0f s more (%.0f s v %.0f s with no front)'%(m['soon']-m['free'],m['soon'],m['free'])
        d.text((ox+8,oy-26),lk+'   |   front %.0fk of our %.0fk strength'%(sum(q[2] for q in m['front'])/1000,sum(q[2] for q in m['own'])/1000),fill='#ffe23b',font=ft(19))
    d.text((8,im.size[1]-28),'BLUE ground: our front is there before a raid of %d can be   RED: the raid is there first   yellow: its quickest way in   bright diamonds: the front, pale: tanks at home, red: theirs'%C.P['NUM'],fill='#dddddd',font=ft(19)); im.save(out)
