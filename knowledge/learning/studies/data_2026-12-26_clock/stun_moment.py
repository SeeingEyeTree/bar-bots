"""NEEDS 7:18 with stun known (map_clock STUN_S): ours / theirs at the stunned Gators, now and in 3 / 5 / 10 / 20 s; STUN_S = 0 is the clock as it was in step 1."""
import sys,os
sys.path.insert(0,'knowledge/learning/studies/data_2026-12-26_clock')
import clock_run as K
tm=lambda f:'%d:%02d'%(f//1800,f//30%60)
def fn(c,f,U,B,lua):
    st=[t for t in c.tracks.values() if t.stun]
    return tm(f)+' stunned in sight %d | '%len(st)+' '.join('%ds %.1f'%(s,(a+100)/(b+100)) for s in(0,3,5,10,20) for a,b in [c.At(5450,8590,s,600)])
for ss in(0,5):
    print('STUN_S',ss)
    for l in K.play('u_NEEDS',0,{'STUN_S':ss},ask={f:fn for f in(12900,12960,13020,13080,13140,13200,13260)}): print('  ',l)
