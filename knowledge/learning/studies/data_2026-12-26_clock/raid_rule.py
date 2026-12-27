"""The raid rule over games: raids that left, what the space test said, eco lost on both sides by 10 and 12 min.   python .../raid_rule.py [n newest MAPS v BLITZ games]"""
import sys,glob,json,re,collections
gs=sorted(glob.glob('game_results/*CORE_v5_MAPS_vs_CORE_T1G_BLITZ/result.json'))[-int(sys.argv[1]) if len(sys.argv)>1 else -6:]
for g in gs:
    r=json.load(open(g)); E=r['bot_echo'].get('0',[])
    raids=[e for e in E if re.search(r'PARTY \d+: ',e)]; q=[e for e in E if 'RAID? ' in e]
    say=collections.Counter(e.rsplit('; ',1)[1].strip() for e in q)
    def c(t,f):
        x=[k for k in r['tracker_timeline'] if k['kind']=='combat' and k['team']==t and k['frame']<=f]; return x[-1] if x else {}
    print(g.split('\\')[-2][9:15],'raids',len(raids),dict(say),'win',r['winner'],r['end_reason'],'desync',r['desync'],'lua',len(r['lua_errors']))
    for f in(18000,21600):
        a,b=c(0,f),c(1,f); print('   %2d min  eco lost to the enemy: ours %5d (%2d cons)  theirs %5d (%2d cons) | army lost ours %6d theirs %6d'%(f/1800,a.get('lost_enemy_eco_mv',-1),a.get('lost_cons',-1),b.get('lost_enemy_eco_mv',-1),b.get('lost_cons',-1),a.get('lost_enemy_army_mv',-1),b.get('lost_enemy_army_mv',-1)))
    if g==gs[-1]:
        for e in E:
            if re.search(r'PARTY|RAID\?',e): print('     ',e[:260])
