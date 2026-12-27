"""The user's mirror game: 8:50 as it stood, and the path of each of the three raids with times.   python .../raid_paths_picture.py out.png <infolog>
Green = at the moment it left, the raid is there before 1.5 x its strength of their TANKS can be (labs and towers not counted); dark = it is not."""
import sys; sys.path.insert(0,__import__('os').path.dirname(__import__('os').path.abspath(__file__)))
from fronts_track import *
import front_control as FC, hold as Hd
from PIL import Image, ImageDraw, ImageFont
s=T(sys.argv[2]); H=s.track(5,13.9); ks=sorted(H,key=lambda k:H[k]['born']); at={chr(65+i):dict(H[k]['seq']) for i,k in enumerate(ks)}
ft=lambda q:ImageFont.truetype('arial.ttf',q); X0,X1,Z0,Z1=1000,11800,1800,9900; W=1000; k=W/(X1-X0); HH=int((Z1-Z0)*k); im=Image.new('RGB',(W*2+10,(HH+42)*2+32),'#222222'); d=ImageDraw.Draw(im); PP=lambda x,z:((x-X0)*k,(z-Z0)*k)
def lab(D,x,y,t,c,q=19): D.text((x,y),t,fill=c,font=ft(q),stroke_width=3,stroke_fill='black')
def base(f,mark,shade=None):
    pan=Image.new('RGB',(W,HH),'#454541'); D=ImageDraw.Draw(pan,'RGBA')
    if shade is not None:
        for i in range(FC.N):
            for j in range(FC.N): D.rectangle((*PP(i*384,j*384),*PP(i*384+384,j*384+384)),fill=(60,190,80,75) if shade[i,j] else (0,0,0,70))
    for b in s.B.values():
        if b[0]<=f<b[1]: x,y=PP(b[4],b[5]); D.rectangle((x-2,y-2,x+2,y+2),fill='#7f97d8' if b[2]==0 else '#c08a84')
    for side in(1,0):
        for u,v in s.tanks(f,side).items():
            x,y=PP(v[1],v[2]); r=4+Hd.M(v[0])/110; D.polygon([(x,y-r),(x+r,y),(x,y+r),(x-r,y)],fill='#e8261b' if side else '#ffd23b' if u in mark else '#4da3ff',outline='black')
    return pan,D
def put(i,pan,t): ox,oy=(i%2)*(W+10),(i//2)*(HH+42)+36; im.paste(pan,(ox,oy)); d.text((ox+8,oy-30),t,fill='white',font=ft(23))
f=s.at((8*60+50)*30); g=at['D'][f]; pan,D=base(f,g); i=s.state(f,g); x,y=PP(i['x'],i['z']); lab(D,x-60,y-46,'the raid: %d tanks, %.0fk'%(i['n'],i['w']/1000),'#ffd23b'); c=s.state(f,at['C'][f]); tot=lambda q:sum(K.ms(v[0]) for v in s.tanks(f,q).values())/1000
h=set(s.tanks(f,0))-set(g); mid=[s.U[f][0][u] for u in at['C'][s.at(15300)] if u in s.U[f][0] and u not in g]; mx,mz=np.median([v[1] for v in mid]),np.median([v[2] for v in mid]); x,y=PP(mx,mz); lab(D,x-290,y+60,'the middle: %d tanks, 450 back from where it was, holds here until 9:36'%len(mid),'#8cc4ff')
later=[s.U[s.at(16200)][0][u] for u in at['C'][s.at(15300)] if u in s.U[s.at(16200)][0] and u not in g]; a=PP(mx,mz); b=PP(np.median([v[1] for v in later]),np.median([v[2] for v in later])); D.line((a,b),fill='#8cc4ff',width=5); D.ellipse((b[0]-7,b[1]-7,b[0]+7,b[1]+7),fill='#8cc4ff'); lab(D,b[0]-40,b[1]-30,'9:00','#8cc4ff',17)
put(0,pan,'8:50  your last order to the middle.  ours %.0fk, theirs %.0fk in all'%(tot(0),tot(1))); print('8:50 middle left',len(mid),'c',c['w'],c['foe'])
def raid(i,key,t0,t1,name):
    f0=s.at(t0); us=set(at[key][min(at[key],key=lambda q:abs(q-(f0+(0 if key!='D' else 360))))]); us={u for u in us if u in s.tanks(f0,0)}; t=s.tanks(f0,0); w=sum(K.ms(t[u][0]) for u in us); sp=min(Q.sp(t[u][0]) for u in us); x,z=Q.med([t[u] for u in us])
    en=[(v[1],v[2],K.ms(v[0]),Q.sp(v[0])) for v in s.tanks(f0,1).values()]; sh=FC.shut(en,w); arr,_=FC.reach(sh,[(x,z)],sp,np.zeros((FC.N,FC.N),bool)); op=np.isfinite(arr); pan,D=base(f0,us,op); P=[]
    for f in [f for f in s.F if f0<=f<=t1]:
        L=[s.U[f][0][u] for u in us if u in s.U[f][0]]
        if len(L)>=2 or len(L)==len(us): P.append((f,*Q.med(L),len(L)))
    pt=[PP(q[1],q[2]) for q in P]; D.line(pt,fill='#ffd23b',width=5,joint='curve'); last=-1e9; used=[]
    for (f,_,_,n),(x_,y_) in zip(P,pt):
        if f-last>=450 or f==P[-1][0]:
            last=f; D.ellipse((x_-6,y_-6,x_+6,y_+6),fill='#ffd23b',outline='black'); 
            if all(math.hypot(x_-a-0,y_-b)>34 for a,b in used): used.append((x_,y_)); lab(D,x_+9,y_-24,'%s (%d)'%(tm(f),n),'#fff2b0',16)
    back=[q for q in s.B.values() if q[2]==1 and q[0]<=f0<q[1]]; bx=np.median([q[4] for q in back]); I=lambda north:[(a,b) for a in range(FC.N) for b in range(FC.N) if op[a,b] and FC.XS[a]>bx-600 and (FC.XS[b]<4300 if north else FC.XS[b]>8000)]
    print(name,'strength',round(w),'speed',sp,'open cells beside their eco north',len(I(True)),'south',len(I(False)),'first arrival',min([arr[q] for q in I(True)] or [0]),min([arr[q] for q in I(False)] or [0]),'path end',P[-1])
    put(i,pan,'%s: left %s with %d tanks, %.1fk'%(name,tm(f0),len(us),w/1000))
raid(1,'D',(8*60+24)*30,(11*60+24)*30,'Raid 1'); raid(2,'E',(10*60+48)*30,(12*60+9)*30,'Raid 2'); raid(3,'F',(12*60+9)*30,(13*60+30)*30,'Raid 3')
d.text((8,im.size[1]-28),'yellow: the raid and its path, time (tanks left)   blue: ours   red: theirs, at the moment it left   green: it gets there before 1.5x its strength of their tanks (labs not counted)',fill='#dddddd',font=ft(20)); im.save(sys.argv[1])
