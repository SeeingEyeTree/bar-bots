"""Who killed their eco: raiders or the rest.  A building of theirs that went is a kill when one of our tanks was within 450 of it (else they ate it themselves); it is the raiders' when at least half of those tanks were on a raid.
raiders = units whose trace ended 'party' (named when they died; a raid's survivors count as the rest).  python .../raid_kills.py <game no> <result stamp> [minute from]"""
import sys,glob,json,re,math,collections; sys.path[:0]=['knowledge/learning/studies/data_2026-12-26_clock','knowledge/learning/studies/data_2026-12-26_fights']
import raids as R, paths as Q
S='C:/Users/malco/AppData/Local/Temp/claude/s/532574022365/scratchpad/'; g,d=sys.argv[1:3]
I=S+'fog%s/m_game%s/infolog.txt'%(g,g); U,B=R.load(I); F=sorted(U)
E=json.load(open(glob.glob('game_results/'+d+'*/result.json')[0],encoding='utf-8'))['bot_echo']['0']
rd={int(m[1]) for l in E for m in [re.search(r'lead (\d+) lost.*party$',l.strip())] if m}
CON=('corcv','corca','armcv','armca','coracv','coraca','armacv','armaca')
END=12*1800-60; K=collections.defaultdict(lambda:[0,0,0]); M=collections.defaultdict(lambda:[0]*3); ate=0; where=collections.Counter()
import bisect
for i,q in B.items():
    if q[2]!=1 or not 0<q[1]<=END: continue
    f=F[max(0,bisect.bisect_left(F,q[1])-1)]; near=[u for u,v in U[f][0].items() if Q.tank(v[0]) and math.hypot(v[1]-q[4],v[2]-q[5])<=450]
    if not near: ate+=q[6]; continue
    w='raid' if 2*sum(u in rd for u in near)>=len(near) else 'rest'; b=q[1]//1800; M[b][w=='rest']+=q[6]
    if w=='raid': where[q[3]]+=1
for l in open(I,errors='replace'):
    m=re.search(r'\[PK\] (\d+) (\d) (\d+) (\w+) (\d+) (\d+) (\d+)',l)
    if not m or m[2]!='1' or m[4] not in CON or int(m[1])>END: continue
    f=F[max(0,bisect.bisect_left(F,int(m[1]))-1)]; near=[u for u,v in U[f][0].items() if Q.tank(v[0]) and math.hypot(v[1]-int(m[5]),v[2]-int(m[6]))<=450]
    if near: K[int(m[1])//1800][0 if 2*sum(u in rd for u in near)>=len(near) else 1]+=1
r=sum(v[0] for v in M.values()); o=sum(v[1] for v in M.values())
print('game %s: %d raiders died | their buildings killed: raiders %d, the rest %d metal (gone with none of ours near %d) | cons: raiders %d, the rest %d'%(g,len(rd),r,o,ate,sum(v[0] for v in K.values()),sum(v[1] for v in K.values())))
if g=='17':
    print('  by minute (raiders, rest):',{b:tuple(M[b][:2]) for b in sorted(M)},'| raiders:',dict(where))
    T=lambda f:'%d:%02d'%(f//1800,f//30%60)
    for u in sorted(rd):
        s=[(f,U[f][0][u]) for f in F if u in U[f][0]]; pick=[x for x in s if x[0]%900==0 and x[0]>=15300]
        print('  ',u,s[-1][1][0],'dies',T(s[-1][0]),' '.join('%s %.1f,%.1f'%(T(f),v[1]/1e3,v[2]/1e3) for f,v in pick))
