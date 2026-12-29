"""What the clock says at NEEDS 10:36, by the size of the squad (2026-12-26_whose_turn_is_it.md)."""
import sys,os,math,collections as C
sys.path.insert(0,'knowledge/learning/studies/data_2026-12-26_clock')
import clock_run as K, raids as R
tm=lambda f:'%d:%02d'%(f//1800,f//30%60)
p=os.path.join(K.FOG,'u_NEEDS','infolog.txt'); U,B=R.load(p)
# our losses round the 7:18 raid
print('our buildings lost 7:00-9:00:',[(tm(b[1]),b[3],int(b[4]),int(b[5])) for b in sorted(B.values(),key=lambda b:b[1]) if b[2]==0 and 12600<=b[1]<=16200])
F=sorted(U); f0=min(F,key=lambda q:abs(q-13140)); ids=[u for u,v in U[f0][1].items() if v[0]=='corgator' and math.hypot(v[1]-5450,v[2]-8590)<350]
for u in ids: print('stunned group',u,[(tm(f),U[f][1][u][1:]) if u in U[f][1] else (tm(f),'dead') for f in range(f0-450,f0+721,90)])
import types
def hook(name,side,at,fn):
    src=open('knowledge/learning/studies/data_2026-12-26_clock/clock_run.py',encoding='utf-8').read().replace("        c.Step(f)\n","        c.Step(f)\n        if f==AT: FN(c,f,doors); return\n")
    m=types.ModuleType('h'); m.__file__=K.__file__; m.AT=at; m.FN=fn; exec(compile(src,'h','exec'),m.__dict__); m.play(name,side,{})
def show(c,f,doors):
    print('=== clock at',tm(f)); 
    for n,x,z in(('group',8002,5337),('sent to',8594,4809),('their com',9095,5812)):
        for s in(0,10,20): a,b=c.At(x,z,s,700); print('  ',n,'in',s,'s: ours %d theirs %d ratio %.1f'%(a,b,(a+100)/(b+100)))
        print('   need',[round(v,1) for v in c.AirNeed(x,z,8)],'AA',list(c.AA(x,z,8)),'last look',c.Viewed(x,z))
    print('   pools',dict(c.Pools()))
    D=[d for d in doors(c).values()]; print('   doors',len(D)); O=[(d.m,round(d.x),round(d.z),round(d.eta),None if d.shut is None else round(d.shut),round(d.need),round(d.looked) if d.looked is not None else None) for d in D]
    print('   metal,x,z, 5 tanks there in s, shut after s, Shurikens needed, looked s ago'); [print('    ',o) for o in sorted(O,key=lambda o:-o[0])[:14]]
    print('   open for good (60 s+):',sum(d.shut is None for d in D),' open 10 s after arrival:',sum(d.shut is None or d.shut>d.eta+10 for d in D))
def show7(c,f,doors):
    print('=== clock at',tm(f))
    for n,x,z in(('Gators',4978,8456),('stunned',5450,8590)):
        for s in(0,10,20): a,b=c.At(x,z,s,600); print('  ',n,'in',s,'s: ours %d theirs %d ratio %.1f'%(a,b,(a+100)/(b+100)))
    print('   pools',dict(c.Pools()),'groups',[(round(g.x),round(g.z),g.n,round(g.w)) for g in c.Groups().values()])

def sz(c,f,doors):
    for n in(3,5,10,22,40):
        D=list(c.Doors(n,60).values()); ok=[d for d in D if d.shut is None or d.shut>d.eta+10]; print(tm(f),'squad',n,'open 10 s after arrival: %d of %d, %d of %d metal'%(len(ok),len(D),sum(d.m for d in ok),sum(d.m for d in D)),'| never shut in 60 s:',sum(d.shut is None for d in D),[(round(d.x),round(d.z),round(d.m)) for d in sorted(ok,key=lambda d:-d.m)[:4]])
hook('u_NEEDS',0,19080,sz)
