"""knowledge/combat/unit_stats.json -> bar_framework/unit_strength.lua (the strength the ground-map study used, clock_run.ms).  python spectator_phi/strength_table.py"""
import json,math,os
H=os.path.dirname(os.path.abspath(__file__)); S=json.load(open(os.path.join(H,'..','knowledge','combat','unit_stats.json')))
def ms(n,s):
    if s.get('static'): return 0 if s.get('dps_g',0)<=0 or n in('cormex','corwin','cornanotc') else 1.1*math.sqrt(s['dps_g']*max(1,s['hp']))*(max(230,s['range_g'])/230)**.7
    return s.get('meq') or 0
open(os.path.join(H,'..','bar_framework','unit_strength.lua'),'w',newline='\n').write('-- made by spectator_phi/strength_table.py from knowledge/combat/unit_stats.json\nreturn {\n'+''.join('    %s = %.0f,\n'%(n,ms(n,s)) for n,s in sorted(S.items()))+'}\n')
