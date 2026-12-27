"""The fronts of fronts_track.py as maps, one colour each.   python .../fronts_picture.py out.png name=infolog "m:ss|title" ..."""
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from fronts_track import *
import hold as Hd
from PIL import Image, ImageDraw, ImageFont
out,a=sys.argv[1:3]; A=sys.argv[3:]; n,p=a.split('='); s=T(p); H=s.track(5,13); ks=sorted(H,key=lambda k:H[k]['born']); COL=['#5fd35f','#f2f2f2','#4da3ff','#ffd23b','#ff9d2e','#e07bff','#58e0d8','#ff7bb0']
ft=lambda q:ImageFont.truetype('arial.ttf',q); X0,X1,Z0,Z1=1000,11800,2400,9600; W=900; k=W/(X1-X0); HH=int((Z1-Z0)*k); rows=-(-len(A)//2); im=Image.new('RGB',(W*2+10,(HH+40)*rows+34),'#222222'); d=ImageDraw.Draw(im); PP=lambda x,z:((x-X0)*k,(z-Z0)*k)
for i,b in enumerate(A):
    ts,t=b.split('|'); m,q=ts.split(':'); f=s.at((int(m)*60+int(q))*30); pan=Image.new('RGB',(W,HH),'#454541'); D=ImageDraw.Draw(pan)
    for b_ in s.B.values():
        if b_[0]<=f<b_[1]: x,y=PP(b_[4],b_[5]); D.rectangle((x-2,y-2,x+2,y+2),fill='#7f97d8' if b_[2]==0 else '#b07a74')
    of={u:j for j,h in enumerate(ks) for g_,g in H[h]['seq'] if g_==f for u in g}
    for side in(1,0):
        for u,v in s.tanks(f,side).items():
            x,y=PP(v[1],v[2]); r=4+Hd.M(v[0])/110; D.polygon([(x,y-r),(x+r,y),(x,y+r),(x-r,y)],fill='#e8261b' if side else COL[of[u]%8] if u in of else '#8a9be0',outline='black')
    for j,h in enumerate(ks):
        g=[g for g_,g in H[h]['seq'] if g_==f]
        if g:
            i_=s.state(f,g[0]); L=[s.U[f][0][u] for u in g[0]]; x,y=PP(i_['x'],max(v[2] for v in L)); D.text((x-70,y+12),'%s: %d tanks, %.0fk v %.0fk'%(chr(65+j),i_['n'],i_['w']/1000,i_['foe']/1000),fill=COL[j%8],font=ft(20),stroke_width=2,stroke_fill='black')
    ox,oy=(i%2)*(W+10),(i//2)*(HH+40)+36; im.paste(pan,(ox,oy)); d.text((ox+8,oy-30),ts+'  '+t,fill='white',font=ft(22))
d.text((8,im.size[1]-28),'one colour = one front (strength v theirs within 1500)   pale blue: tanks at home or on their way   red: theirs',fill='#dddddd',font=ft(19)); im.save(out)
