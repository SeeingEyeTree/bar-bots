"""A group's allowed paths as a map: green ground = it gets there before it is outgunned (brighter = longer), dark = it does not.  white = the group and the way it really went, yellow = the clock's quiet way to its best place.
python .../path_picture.py <game> <mm:ss> <x> <z> <radius> <seconds of real way> <out.png> [KEEP=..,PIN=..]"""
import sys,os,math
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import numpy as np, clock_run as K, raids as R, paths as Q
from PIL import Image, ImageDraw, ImageFont
def main(name,tm,gx,gz,rad,secs,out,P,side=0,title=None,skip=('corban',),since=None,every=False):       # since = (mm:ss) the group was picked at that time, at gx, gz; every = all our groups, each cell by the best of them
    U,B=R.load(os.path.join(K.FOG,name,'infolog.txt')); at=lambda t:min(U,key=lambda q:abs(q-(int(t.split(':')[0])*60+int(t.split(':')[1]))*30)); f=at(tm); me=U[f][side]; pick=U[at(since or tm)][side]
    ids=[u for u,v in pick.items() if u in me and (v[0] in Q.ASSAULT if skip=='assault' else Q.tank(v[0]) and v[0] not in skip) and (every or math.hypot(v[1]-gx,v[2]-gz)<=rad)]; g=[me[u] for u in ids]; x,z=Q.med(g); w=sum(K.ms(v[0]) for v in g); m=sum(R.cost(v[0]) for v in g); v_=float(np.median([Q.sp(v[0]) for v in g]))
    pic=K.play(name,side,{},ask={f:lambda c,f,U,B,lua:Q.ask(c,U,f,side)})[0]; pic['rest']=[(v[1],v[2],K.ms(v[0])) for u,v in me.items() if u not in ids and Q.tank(v[0])]
    F=Q.field(pic,w,P); arr,prev,worst=Q.quiet(F,x,z,v_,w); V,_,stay=Q.value(pic,F[0],arr,m); b=np.unravel_index(np.argmax(V),V.shape); W=Q.way(prev,b)
    if every:
        stay=np.zeros((Q.N,Q.N)); us={u:me[u] for u in ids}
        for G in R.groups(us):
            h=[us[u] for u in G]; hw=sum(K.ms(v[0]) for v in h); pc=dict(pic,rest=[(v[1],v[2],K.ms(v[0])) for u,v in us.items() if u not in G]); sh=Q.shut_map(pc,hw); ar,_=Q.reach(sh,*Q.med(h),float(np.median([Q.sp(v[0]) for v in h]))); stay=np.maximum(stay,np.where(np.isfinite(ar),np.minimum(60,sh-np.where(np.isfinite(ar),ar,0)),0))
    PX=1100; k=PX/12288; top=44; im=Image.new('RGB',(PX,PX+top+30),'#222'); d=ImageDraw.Draw(im); T=lambda x,z:(x*k,z*k+top); font=lambda n:ImageFont.truetype('arial.ttf',n)
    for i in range(Q.N):
        for j in range(Q.N): s=max(0,min(60,stay[i,j])); d.rectangle((*T(i*Q.CELL,j*Q.CELL),*T((i+1)*Q.CELL,(j+1)*Q.CELL)),fill=(60,int(75+s*1.3),60) if s>=3 else (58,54,54))
    def sq(x,z,r,c,o=None): a,q=T(x,z); d.rectangle((a-r,q-r,a+r,q+r),fill=c,outline=o)
    for q in B.values():
        if q[0]<=f<q[1]: sq(q[4],q[5],8 if q[3] in R.LAB else 4 if q[3]=='cornanotc' else 2,('#4a6fe0','#e03a30')[q[2]!=side] if q[3] in R.LAB else ('#7c97f0','#ff8a80')[q[2]!=side] if q[3]=='cornanotc' else ('#2c4596','#96281f')[q[2]!=side],'black' if q[3] in R.LAB else None)
    for t in(0,1):
        for u,v in U[f][t].items():
            if Q.tank(v[0]): a,q=T(v[1],v[2]); r=4+R.cost(v[0])/110; d.polygon([(a,q-r),(a+r,q),(a,q+r),(a-r,q)],fill='white' if u in ids and not every else ('#4a6fe0','#e03a30')[t!=side],outline='black')
    real=[Q.med(L) for h in sorted(U) if f<=h<=f+secs*30 for L in [[U[h][side][u] for u in ids if u in U[h][side]]] if L]
    if not every: d.line([T(*q) for q in real],fill='white',width=4)
    a,q=T(*W[-1])
    if V[b]>0 and len(W)>1 and not every: d.line([T(*q_) for q_ in W],fill='#ffd84a',width=4); d.ellipse((a-14,q-14,a+14,q+14),outline='#ffd84a',width=4)
    d.text((12,8),(title or name)+' %s: %d units, open ground %d%% of the map'%(tm,len(ids),100*(stay>=3).mean()),font=font(24),fill='white'); d.text((10,PX+top+6),'white: the group and the way it went   yellow: the way the clock picks   green ground: reached before they can outgun it there   big squares: labs, light: nanos',font=font(14),fill='#ccc')
    im.save(out)
    if np.isfinite(arr[b]): print(name,tm,len(ids),'units, strength %d, speed %d | open %d%% | way of the clock: %s, %ds, open there %ds, worst %.2f of us | real: %s'%(w,v_,100*(stay>=3).mean(),[tuple(int(c) for c in q) for q in W[::3]+[W[-1]]],arr[b],stay[b],worst[b],[tuple(int(c) for c in q) for q in real[::4]]))
if __name__=='__main__':
    a=sys.argv[1:]; P=dict(Q.P0); P.update({k:float(v) for k,v in(q.split('=') for q in(a[7].split(',') if len(a)>7 else []))}); main(a[0],a[1],float(a[2]),float(a[3]),float(a[4]),int(a[5]),a[6],P)
