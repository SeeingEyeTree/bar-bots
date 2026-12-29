"""The bot's own flank / guard rows round each group that got in (study 2026-12-26_map_control.md section 7).  python .../intruders_ep.py in.json name=result.json ... [min_eco]"""
import sys,json,re
J=json.load(open(sys.argv[1])); G=dict(a.split('=',1) for a in sys.argv[2:] if '=' in a); lo=float(sys.argv[-1]) if '=' not in sys.argv[-1] else 0
for n,p in G.items():
    e=json.load(open(p,encoding='utf-8'))['bot_echo']['0']; R=[(int(m[1])*60+int(m[2]),m[3]) for m in (re.match(r'\[EP\] (\d+):(\d+) ((?:flank|guard).*)',l) for l in e) if m]
    for r in J:
        if r['n']!=n or r['eco']<lo: continue
        t=r['f']/30; print('\n%s %d:%02d  %d metal (%d) in at %d,%d; known %ds, could %.1f / behind %.1f, met %s; eco lost %d; army %d, main %.2f'%(n,t//60,t%60,r['m'],r['k'],r['x'],r['z'],r['known'],r['could'],r['rear'],r['met'],r['eco'],r['army'],r['main']))
        for s,l in R:
            if t-min(40,r['known']+5)<=s<=t+12 and 'sent' not in l: print('   %+4d %s'%(s-t,l[:210]))
