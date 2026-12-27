"""One row a game: what each side has and has lost to the other, at a minute.   python .../maps_v_vech.py <minute> <result.json | game_results glob> ..."""
import sys,json,glob
m=float(sys.argv[1]); F=[f for a in sys.argv[2:] for f in sorted(glob.glob(a+('' if a.endswith('.json') else '/result.json')))]
print('at %g:00   winner | army ours / theirs | we killed: army, eco (metal) | they killed: army, eco | metal/s ours / theirs'%m)
for f in F:
    r=json.load(open(f)); t=r['tracker_timeline']; g=lambda k,s:next((x for x in reversed(t) if x['kind']==k and x.get('team')==s and x['frame']<=m*1800+30),{})
    a=[g('army',s) for s in(0,1)]; c=[g('combat',s) for s in(0,1)]; e=[g('eco',s) for s in(0,1)]; av=lambda q:q.get('army_mv',q.get('mv',q.get('army_v',0))) or 0
    print('%-52s %s %-10s | %6.0f %6.0f | %6.0f %6.0f | %6.0f %6.0f | %4.0f %4.0f'%(f.replace('\\','/').split('/')[-2][9:60],r['winner'],r['end_reason'],av(a[0]),av(a[1]),c[1].get('lost_enemy_army_mv',0),c[1].get('lost_enemy_eco_mv',0),c[0].get('lost_enemy_army_mv',0),c[0].get('lost_enemy_eco_mv',0),e[0].get('metal_inc_avg',0),e[1].get('metal_inc_avg',0)))
