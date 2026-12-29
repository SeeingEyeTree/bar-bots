"""python look.py <ft_*.json> : what the rounds look like while the game is open (enemy ground army at least a third of ours)."""
import json,sys,collections as C
R=[]
for a in sys.argv[1:]:
    for g,F in json.load(open(a)).items():
        dead=None
        for i,f in enumerate(F):
            if f['f0']>9000 and f['en_army']*3<f['my_army']: dead=f['f0']; break
        for f in F:
            if dead is None or f['f0']<dead: f['g']=g[-40:-12][-22:]; R.append(f)
        print(g[-37:-12],'open until','%d:%02d'%(dead//1800,dead//30%60) if dead else 'the end')
print(len(R),'rounds')
def line(n,L):
    if not L: print('%-34s   0'%n); return
    m=sum(f['my_lost']+f['my_blost'] for f in L); e=sum(f['en_lost']+f['en_blost'] for f in L)
    print('%-34s %4d  we lost %6d  they lost %6d  ratio %.2f  won %3d%%  buildings %3d  in the next 60 s %3d'%(n,len(L),m,e,e/max(1,m),100*sum(f['en_lost']+f['en_blost']>f['my_lost']+f['my_blost'] for f in L)/len(L),sum(f['en_bn'] for f in L),sum(f.get('aft_enb',0) for f in L)))
def split(t,key,cuts):
    print('--',t)
    lo=-1e9
    for c in cuts+[1e9]:
        line('  %s to %s'%('' if lo<-1e8 else lo,'' if c>1e8 else c),[f for f in R if lo<=key(f)<c]); lo=c
rat=lambda a,b:(a+1)/(b+1)
split('strength there at the start, ours / theirs',lambda f:rat(f['my_v'],f['en_v']+f['en_def']),[.5,.8,1.25,2,4])
split('with 20 s of reinforcement on both sides',lambda f:rat(f['my_v']+f['my_r20'],f['en_v']+f['en_def']+f['en_r20']),[.5,.8,1.25,2,4])
split('where (0 our base, 1 theirs)',lambda f:f['along'],[.25,.45,.6,.8])
split('their labs within 1500',lambda f:f['en_labs'],[1,2,4])
split('their nanos within 1500',lambda f:f['en_nanos'],[1,5,15])
print('-- who chose it (the six logged games)'); L=[f for f in R if f['ordered'] is not None]
line('  you ordered units there before',[f for f in L if f['ord_pre']]); line('  only during',[f for f in L if f['ordered'] and not f['ord_pre']]); line('  bot / nobody',[f for f in L if not f['ordered']])
