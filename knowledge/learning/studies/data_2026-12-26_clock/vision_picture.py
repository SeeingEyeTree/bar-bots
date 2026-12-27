"""What a side sees of the ground it controls, as a map.   python .../vision_picture.py <infolog> <side> <out.png> <title> <m:ss> [<m:ss> ...]
green = ours and seen (sight or radar), orange = ours and NOT seen, grey = not ours; blue = us, red = their tanks (all of them; ringed yellow = we do not see it now); white circles = our radar towers"""
import sys,os,math; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from vision import *
from PIL import Image, ImageDraw, ImageFont
def panel(d,ox,oy,W,U,B,f,s,CL,CF,CS,C,nx,nz,t,k0):
    x,z=np.meshgrid((np.arange(nx)+.5)*C,(np.arange(nz)+.5)*C); x,z=x.ravel(),z.ravel(); A=[CH.grow(CH.side(U,B,f,q),x,z) for q in(s,1-s)]; h=CH.held(A[0],A[1])[0]>0; L,R_=[q.ravel() for q in CL[CF[np.argmin(abs(CF-f))]]]; V=L|R_; k=W/(nx*C); a=C*k/2
    for i in range(len(x)):
        c=('#3f7a4d' if V[i] else '#c07a24') if h[i] else ('#5a5a55' if V[i] else '#3b3b38'); d.rectangle((ox+x[i]*k-a,oy+z[i]*k-a,ox+x[i]*k+a,oy+z[i]*k+a),fill=c)
    P=lambda a,b:(ox+a*k,oy+b*k)
    for q in B.values():
        if q[0]<=f<q[1]:
            a,b=P(q[4],q[5]); c='#9db4ff' if q[2]==s else '#ff9b92'
            if q[3]=='corrad' and q[2]==s: d.ellipse((a-7,b-7,a+7,b+7),outline='white',width=3)
            else: d.rectangle((a-1,b-1,a+1,b+1),fill=c)
    vs={k0(u) for g in CS if f-60<g<=f+30 for u in CS[g]}
    for w in(s,1-s):
        for u,v in U[f][w].items():
            if not Q.tank(v[0]): continue
            a,b=P(v[1],v[2]); r=3+H.M(v[0])/110
            if w!=s and u not in vs: d.ellipse((a-r-4,b-r-4,a+r+4,b+r+4),outline='#ffe600',width=3)
            d.polygon([(a,b-r),(a+r,b),(a,b+r),(a-r,b)],fill='#2f55e8' if w==s else '#e8261b',outline='white' if w==s else 'black')
    d.text((ox+8,oy+6),t,fill='white',font=ImageFont.truetype('arial.ttf',22))
if __name__=='__main__':
    p,s,out,title=sys.argv[1],int(sys.argv[2]),sys.argv[3],sys.argv[4]; U,B=R.load(p); F=sorted(U); CL,CS,C,nx,nz=seen(p,s); CF=np.array(sorted(CL)); k0=type(next(iter(U[F[-1]][0]))); ts=sys.argv[5:]; W=620; im=Image.new('RGB',(W*len(ts)+10*(len(ts)-1),W+70),'#222222'); d=ImageDraw.Draw(im)
    d.text((8,6),title,fill='white',font=ImageFont.truetype('arial.ttf',22)); d.text((8,W+42),'green: ours and seen    orange: ours, NOT seen    grey: not ours    blue: us    red: them (yellow ring: not seen now)    white circle: our radar',fill='#dddddd',font=ImageFont.truetype('arial.ttf',17))
    for i,t in enumerate(ts):
        m,q=t.split(':'); f=min(F,key=lambda g:abs(g-(int(m)*60+int(q))*30)); panel(d,i*(W+10),36,W,U,B,f,s,CL,CF,CS,C,nx,nz,t,k0)
    im.save(out)
