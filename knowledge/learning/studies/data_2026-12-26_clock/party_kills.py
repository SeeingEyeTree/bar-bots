# what each raid party killed (within 700 of its units that later died) and lost; made for games 8 and 9 (map_control.md 16).  Recordings: the folder S below, not in the repo
# what died within 700 of the party's (named, later dead) units while it was out, and how much of our other army was within 1500 of that spot
import sys,math,json,glob,re,collections; sys.path[:0]=['knowledge/learning/studies/data_2026-12-26_clock','knowledge/learning/studies/data_2026-12-26_fights']
import numpy as np, raids as R, paths as Q, clock_run as K
S='C:/Users/malco/AppData/Local/Temp/claude/s/532574022365/scratchpad/'
for g,d in(('8','20261226_185631'),('9','20261226_191143')):
    E=json.load(open(glob.glob('game_results/'+d+'*/result.json')[0],encoding='utf-8'))['bot_echo']['0']; U,B=R.load(S+'fog%s/m_game%s/infolog.txt'%(g,g)); F=sorted(U); k0=type(next(iter(U[F[-1]][0]))); sec=lambda l:(lambda m:int(m[1])*60+int(m[2]))(re.search(r'(\d+):(\d+) ',l))
    dead={}; go={}; end={}
    for l in E:
        m=re.search(r'lead (\d+) lost.*party$',l.strip())
        if m: dead[k0(m[1])]=sec(l)
        m=re.search(r'PARTY (\d+): (\d+) of',l)
        if m: go[int(m[1])]=(sec(l),int(m[2]))
        m=re.search(r'PARTY (\d+) over',l)
        if m: end[int(m[1])]=sec(l)
    print('game',g)
    for p,(t0,n) in go.items():
        t1=end.get(p,t0+60); ids=[u for u,t in dead.items() if t0<=t<=t1+1]; fs=[f for f in F if t0*30<=f<=t1*30]; kb=collections.Counter(); km=0; ku=collections.Counter(); far=0; alone=[]
        fb=np.median([(q[4],q[5]) for q in B.values() if q[2]==1 and q[0]<9000],0); seen=set()
        for x,y in zip(fs,fs[1:]):
            P=[(U[x][0][u][1],U[x][0][u][2]) for u in ids if u in U[x][0]]
            if not P: continue
            nr=lambda a,b:min(math.hypot(a-c,b-e) for c,e in P)<=700
            for i,q in B.items():
                if q[2]==1 and x<q[1]<=y and i not in seen and nr(q[4],q[5]): seen.add(i); kb[q[3]]+=1; km+=q[6]
            for u,v in U[x][1].items():
                if u not in U[y][1] and nr(v[1],v[2]): ku['con' if v[0] in('corcv','corca','armcv','armca') else 'tank' if Q.tank(v[0]) else 'other']+=1
            c=np.median(P,0); o=sum(K.ms(v[0]) for u,v in U[x][0].items() if u not in ids and Q.tank(v[0]) and math.hypot(v[1]-c[0],v[2]-c[1])<=1500); alone.append(o); far=max(far,c[0])
        lost=sum(K.ms(next(U[f][0][u] for f in reversed(F) if u in U[f][0])[0]) for u in ids)
        print('  %d %d:%02d out %3d s, %2d of %2d named dead, lost %4.1fk strength | died near them: buildings %d (%.0f metal) %s, %s | our others within 1500: %.1fk'%(p,t0//60,t0%60,t1-t0,len(ids),n,lost/1e3,sum(kb.values()),km,dict(kb.most_common(4)),dict(ku),np.median(alone)/1e3 if alone else -1))
