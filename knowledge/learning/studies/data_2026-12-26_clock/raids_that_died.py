"""Raids of 130+ metal: of those that all died, how many had killed a con or more metal than was sent."""
import sys,json,os
sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
import games as GM
if '--game' in sys.argv:
    ARGS=sys.argv[sys.argv.index('--game')+1:]
    import sys,json
    import raids as R
    print(json.dumps([[r['f0'],r['m'],r['kv'],r['kc'],r['kb'],r['lost']/r['n'],r['out'],r['n']] for s in(0,1) for r in R.run(ARGS[0],s,3,13)]))
else:
    DATA=GM.each(__file__,None)
    import sys,json
    L=[r for g in DATA for r in g if r[1]>=130]
    for a,b in((3,5.5),(5.5,8),(8,13)):
        q=[r for r in L if a*1800<=r[0]<b*1800]; d=[r for r in q if r[6]=='dead']
        print('%s-%s min: raids %d, all died %d | of the dead: killed a con %d, killed more metal than sent %d, either %d'%(a,b,len(q),len(d),sum(r[3]>0 for r in d),sum(r[2]>r[1] for r in d),sum(r[3]>0 or r[2]>r[1] for r in d)),'| survived %d: con %d, more metal %d'%(len(q)-len(d),sum(r[3]>0 for r in q if r[6]!='dead'),sum(r[2]>r[1] for r in q if r[6]!='dead')))
