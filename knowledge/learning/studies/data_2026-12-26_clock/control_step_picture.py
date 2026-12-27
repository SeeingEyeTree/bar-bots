"""One moment of control_step.py: the ground each side holds, the main group, where it went in 20 s and the step that gains most, and the ground held from there.   CLOCK_FOG=... python .../control_step_picture.py <stp.json> <name> <side> <min:sec> <out.png>"""
import sys,os,json,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q, hold as H, control_history as CH
from PIL import Image, ImageDraw, ImageFont
p,n,s,t,out=sys.argv[1:6]; s=int(s); a,b=t.split(':'); f0=(int(a)*60+int(b))*30; r=min((q for q in json.load(open(p)) if q['n']==n and q['s']==s),key=lambda q:abs(q['f']-f0)); f=r['f']; U,B=R.load(os.path.join(K.FOG,n,'infolog.txt'))
X,Z=CH.XX,CH.ZZ; o=[CH.side(U,B,f,k) for k in(0,1)]; A=[CH.grow(q,X,Z) for q in o]; ids={u:v for u,v in U[f][s].items() if Q.tank(v[0])}; G=set(max(R.groups(ids),key=lambda q:sum(H.M(ids[u][0]) for u in q))); rest=[(v[1],v[2],H.M(v[0]),Q.sp(v[0])) for u,v in ids.items() if u not in G]; m=sum(H.M(ids[u][0]) for u in G); v=np.median([Q.sp(ids[u][0]) for u in G]); base=CH.grow((rest,o[s][1],o[s][2]),X,Z); T=np.arange(0,H.H0['H']+1,5)
put=lambda x,z:base+m*(np.maximum(0,np.hypot(X-x,Z-z)-500)*1.15/v<=T[:,None]); W=900; k=W/12288; im=Image.new('RGB',(2*W+20,W+70),'white'); d=ImageDraw.Draw(im,'RGBA'); F=lambda q:ImageFont.truetype('arial.ttf',q)
for j,(own,tt) in enumerate(((put(*r['did']),'Where the group went, 20 s later: net ground %+.0f'%r['went']),(put(*r['to']),'The step that gains most: net ground %+.0f'%r['best']))):
    ox=j*(W+20); d.rectangle((ox,60,ox+W,60+W),fill=(150,146,134,255)); us,_=CH.held(own,A[1-s]); th,_=CH.held(A[1-s],own); c=Q.CELL*k
    for i in range(len(X)):
        g,h=us[i]>0,th[i]>0; col=(40,150,60,120) if g and not h else (190,40,30,110) if h and not g else (190,170,40,70) if g and h else None
        if col: x,y=ox+(X[i]*k-c/2),60+(Z[i]*k-c/2); d.rectangle((x,y,x+c,y+c),fill=col)
    for q in B.values():
        if q[0]<=f<q[1]: x,y=ox+q[4]*k,60+q[5]*k; e=4 if q[3] in R.LAB else 1.5; d.rectangle((x-e,y-e,x+e,y+e),fill=(70,100,255,255) if q[2]==s else (255,70,50,255))
    for w in(0,1):
        for u,q in U[f][w].items():
            if Q.tank(q[0]): x,y=ox+q[1]*k,60+q[2]*k; d.ellipse((x-4,y-4,x+4,y+4),fill=((255,255,255,255) if u in G else (70,100,255,255)) if w==s else (255,70,50,255),outline=(0,0,0,255))
    a0=[ox+r['frm'][0]*k,60+r['frm'][1]*k]; e=r['did'] if j==0 else r['to']; a1=[ox+e[0]*k,60+e[1]*k]; d.line(a0+a1,fill=(255,215,40,255),width=6); d.ellipse((a1[0]-12,a1[1]-12,a1[0]+12,a1[1]+12),outline=(255,215,40,255),width=5); d.text((ox+8,8),tt,font=F(22),fill='black')
    d.text((ox+8,36),'%s %d:%02d   white = main group, blue = rest of its side, red = enemy.  Green: ours, red: theirs, yellow: whoever gets there first'%(n,f//1800,f//30%60),font=F(14),fill='black')
im.save(out); print(r['n'],r['s'],f//1800,f//30%60,r['now'],r['went'],r['best'],len(G))
