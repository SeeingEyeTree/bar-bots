"""The swing table: 2.5k ground against 5k with n Shurikens and k Lashers (combat_arena.py --set stun --units ..., stun.lua SWING; #304).  python knowledge/combat/swing_2026-12-26/table.py
won = more of ours left than of theirs, as a share of what each brought (a fight ends when one ground army is dead, or after 90 s)"""
import json,glob,os,collections as C
H=os.path.dirname(os.path.abspath(__file__))
def rows(p): return [r for r in map(json.loads,open(p,encoding='utf-8')) if r.get('stun')]
def cnt(s): return {a.split(':')[0]:int(a.split(':')[1]) for a in s.split('+')}
def show(p,key):
    G=C.defaultdict(list)
    for r in rows(p): s=r['stun']; G[key(s)].append(s)
    for k in sorted(G):
        q=G[k]; n=len(q); m=lambda f:sum(f(s) for s in q)/n
        print('  %-46s n %2d | won %3d%% | ours left %3d%%, theirs left %3d%% | Shurikens lost %4.1f | most stunned at once %3d%%'%(k,n,100*m(lambda s:s['ga1']/s['ga0']>s['gb1']/s['gb0']),100*m(lambda s:s['ga1']/s['ga0']),100*m(lambda s:s['gb1']/s['gb0']),m(lambda s:s['n']-s['sh1']),100*m(lambda s:s['best'])))
key=lambda s:'%d AA, %2d Shurikens (%.1f v %.1fk)'%(cnt(s['foe']).get('cormist',0),s['n'],s['ga0']/1000,s['gb0']/1000)
for f in('fine_0','fine_aa','grid','even','triple'):
    if os.path.exists(os.path.join(H,f+'.jsonl')): print(f); show(os.path.join(H,f+'.jsonl'),key)
if os.path.exists(os.path.join(H,'timing.jsonl')): print('timing: the Shurikens go in when the grounds are this far apart (700 in the grid)'); show(os.path.join(H,'timing.jsonl'),lambda s:key(s)+' gap %4d'%s['cfg']['gap'])
print('ladder: more ground instead of Shurikens')
for p in sorted(glob.glob(os.path.join(H,'ladder_*.jsonl'))): show(p,key)
