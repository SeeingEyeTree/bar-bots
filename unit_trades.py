# unit_trades.py <log name in %TEMP% without .log, or a path to an infolog>[:team] ...   (single-client infologs)
# Per unit type: metal built, lost to the enemy, killed, own units killed (friendly fire).  Every event is logged once by each side that sees it (<T0>, <T1>): events with the same frame and text count max(T0, T1) times
import re,sys,collections,os
AIR=set('corveng corvamp corshad corhurc corape corbw corfink corca coraca corcrwh'.split())
ARMY=set('corgator corraid corlevlr corak correap cormist corban corgol cordemon corthud corstorm corveng corbw corsumo corape corvamp corsent cormort corgol corcan corhurc corshad'.split())
for a in sys.argv[1:]:
    tag,me=(a[:-2],a[-1]) if a[-2:] in (':0',':1') else (a,'0'); foe='1' if me=='0' else '0'
    ev=collections.defaultdict(lambda:[0,0])
    for l in open(tag if os.path.exists(tag) else f"{os.environ['TEMP']}/{tag}.log",errors='replace'):
        m=re.search(r'<T(\d)> \[STATS\] (built|destroyed) frame=(\d+) team=(\d) def=(\w+) mv=(\d+)(?:.*attacker_team=(-?\d) attacker_def=(\S+))?',l)
        if m and int(m[3])<20*1800: ev[m.groups()[1:]][int(m[1])]+=1
    B,N,L,K,A,E,F=[collections.Counter() for _ in range(7)]
    for (k,f,t,d,mv,at,ad),(x,y) in ev.items():
        n=max(x,y);v=int(mv)*n
        if k=='built' and t==me: B[d]+=v;N[d]+=n
        if k=='destroyed' and t==me and (at==foe or (at=='-1' and d in AIR)): L[d]+=v
        if k=='destroyed' and t==me and at==me and ad in ARMY: F[ad]+=v       # our own splash / death explosions
        if k=='destroyed' and t==foe and at==me: K[ad]+=v;A[ad]+=v*(d in ARMY)
    print(tag,'| unit, n built, metal built, lost to the enemy, killed, of it army, own units killed | killed per metal built, net of own')
    for d,_ in (B+K).most_common(60):
        if K[d]>300 or (d in ARMY and B[d]>1000): print(f"  {d:10}{N[d]:5}{B[d]:8}{L[d]:8}{K[d]:8}{A[d]:8}{F[d]:8}   {K[d]/max(1,B[d]):.2f}  {(K[d]-F[d])/max(1,B[d]):.2f}")
