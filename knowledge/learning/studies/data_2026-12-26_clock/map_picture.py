"""A moment of a recorded game as a map, to show the user instead of coordinates.  python .../map_picture.py  (CLOCK_FOG = the recordings) -> data_2026-12-26_clock/maps/*.png
Blue = the user, red = the enemy (all of it, not only what was seen), white = the group, yellow = the place the careful clock names, green = the way the group really went in the next 60 s."""
import sys,os,math,json
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R
from PIL import Image, ImageDraw, ImageFont
X0,Z0,X1,Z1,PX=3500,1900,12288,9300,1100      # the part of the map drawn, width in pixels
T=lambda n:n not in R.NO and n!='corfav'; tm=lambda f:'%d:%02d'%(f//1800,f//30%60)
def draw(name,title,rf,out):
    W=json.load(open(os.path.join(K.FOG,'paper.json'))); r=min((r for r in W if r[0]=='V' and r[1]==name and r[2]==0 and r[10]['safe']),key=lambda r:abs(r[3]-600-rf)); p=os.path.join(K.FOG,name,'infolog.txt'); U,B=R.load(p); F=sorted(U); f=min(F,key=lambda q:abs(q-(r[3]-600)))
    q=min((q for q in R.run(p,0,5.5,13) if q['f0']==r[3]),key=lambda q:abs(q['m']-r[4])); ids=[u for u in q['u'] if u in U[f][0] and T(U[f][0][u][0])]; sx,sz=r[10]['safe'][5:7]; gx,gz=r[10]['at']
    k=PX/(X1-X0); H=int((Z1-Z0)*k); top=44; im=Image.new('RGB',(PX,H+top+30),'#222222'); d=ImageDraw.Draw(im); d.rectangle((0,top,PX,top+H),fill='#454541'); P=lambda x,z:((x-X0)*k,(z-Z0)*k+top); font=lambda n:ImageFont.truetype('arial.ttf',n)
    def mark(x,z,kind,r,c,e):
        a,b_=P(x,z)
        if not(0<=a<=PX and top<=b_<=top+H): return
        if kind=='s': d.rectangle((a-r,b_-r,a+r,b_+r),fill=c,outline=e)
        elif kind=='d': d.polygon([(a,b_-r),(a+r,b_),(a,b_+r),(a-r,b_)],fill=c,outline=e)
        else: d.ellipse((a-r,b_-r,a+r,b_+r),fill=c,outline=e); d.line((a-r+2,b_,a+r-2,b_),fill=e,width=2); d.line((a,b_-r+2,a,b_+r-2),fill=e,width=2)
    COL={0:('#4a6fe0','#2c4596'),1:('#e03a30','#96281f')}
    live=[b for b in B.values() if b[0]<=f<b[1]]
    for b in live:
        if b[3] not in R.LAB and b[3]!='cornanotc': mark(b[4],b[5],'s',2,COL[b[2]][1],None)
    for b in live:
        if b[3]=='cornanotc': mark(b[4],b[5],'n',5,COL[b[2]][1],'black')
    for b in live:
        if b[3] in R.LAB: mark(b[4],b[5],'s',9,COL[b[2]][0],'black')
    for t in(0,1):
        for u,v in U[f][t].items():
            if T(v[0]) and u not in ids: mark(v[1],v[2],'d',5+R.cost(v[0])/90,COL[t][0],'white' if t==0 else 'black')
            elif v[0] in('corcom','armcom'): a,b_=P(v[1],v[2]); d.ellipse((a-11,b_-11,a+11,b_+11),fill=COL[t][0],outline='#ffffff',width=3)
    way=[]
    for q_ in F:
        if f<=q_<=f+1800:
            v=[U[q_][0][u] for u in ids if u in U[q_][0]]
            if v: way.append((np.median([a[1] for a in v]),np.median([a[2] for a in v])))
    if len(way)>1:
        d.line([P(*w) for w in way],fill='#7dff7d',width=4); a,b_=P(*way[-1]); d.ellipse((a-6,b_-6,a+6,b_+6),fill='#7dff7d'); d.text((a+10,b_-24),'went here',font=font(17),fill='#7dff7d',stroke_width=2,stroke_fill='black')
    a,b_=P(sx,sz); A=P(gx,gz); n=int(math.dist(A,(a,b_))/14)
    for i in range(0,n,2): d.line((A[0]+(a-A[0])*i/n,A[1]+(b_-A[1])*i/n,A[0]+(a-A[0])*(i+1)/n,A[1]+(b_-A[1])*(i+1)/n),fill='#ffd84a',width=3)
    d.ellipse((a-26,b_-26,a+26,b_+26),outline='#ffd84a',width=4); d.text((a+20,b_-48),"the clock's place",font=font(19),fill='#ffd84a',stroke_width=2,stroke_fill='black')
    for u in ids: v=U[f][0][u]; mark(v[1],v[2],'d',8,'white','black')
    d.text((12,8),'%s   %s'%(title,tm(f)),font=font(24),fill='white'); d.text((10,top+H+6),'white: the group (green: its next 60 s)   diamonds: tanks   big squares: labs   round: nanos   big circle, white rim: commander   right side = map edge',font=font(14),fill='#cccccc')
    im.save(out); print(name,tm(f),len(ids),'tanks -> way end',[round(q) for q in way[-1]] if way else None)
if __name__=='__main__':
    H=os.path.join(os.path.dirname(os.path.abspath(__file__)),'maps')
    for n,t,m,s in(('u_UPG','v UPG',12,28),('u_BLZ2','second Blitz game',7,7),('u_BLZ3','third Blitz game',10,25)): draw(n,t,(m*60+s)*30,os.path.join(H,'%s_%d-%02d.png'%(n,m,s)))
