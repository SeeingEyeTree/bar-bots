# ecosim/army_price.py (2026-12-22): what early army costs the eco.  Run from the repo root:  python ecosim/army_price.py 1-8 [version,version]
# Each version pays an army bill (ecosim/patches/army_bill.lua) or orders real guards; results land in ecosim/runs/.  Questions #81.
import sys,os,json,statistics as st,ctypes,re
from concurrent.futures import ProcessPoolExecutor
sys.path.insert(0,os.getcwd()); import eco_sim as es
B='candidates/CORE_v5_BANDS_VECH'
OFF={"macro":{"STARTER_ARMY":False}}
G=dict(UNIT="corgator",GUARD_INC=[55,110,170,230],GUARD_UNTIL=21600,GO_INC=1e9,SHARE=0.08)
V={'base':(OFF,'')}
for s in(.1,.2,.3,.5): V[f'share{int(s*100)}']=(OFF,f'share:{s}:240:420')
for t in(4,5,6,7): V[f'4gat@{t}']=(OFF,f'lump:480:{t*60}:60')
for t in(5,6,7): V[f'10gat@{t}']=(OFF,f'lump:1200:{t*60}:60')
V['guards_real']=({"macro":{"STARTER_ARMY":G}},'')
V['guards_bill']=(OFF,'lump:120:260:10;lump:120:310:10;lump:120:355:10;lump:120:390:10')
def job(a):
    k,seed=a
    ctypes.windll.kernel32.SetPriorityClass(ctypes.windll.kernel32.GetCurrentProcess(),0x4000)
    o,b=V[k]; os.environ['ARMY_BILL']=b
    cfg={"bot":B,"minutes":10,"vacuum":False,"set":o,"presets":{},"phys":{},"seed":seed,"patch":"ecosim/patches/army_bill.lua"}
    try: r=es.simulate(cfg)
    except Exception as e: return k,seed,{'crash':repr(e)[:300]}
    tl=r['timeline']; at=lambda f:min(tl,key=lambda x:abs(x['frame']-f))
    out={'err':len(r['errors'])}
    for m in range(5,11):
        a,z=at((m-.5)*1800),at(m*1800); out[f'i{m}']=(z['mprod']-a['mprod'])/((z['frame']-a['frame'])/30)
    out['mprod']=at(18000)['mprod']
    for m in(6,7,8,10): out[f'army{m}']=sum(e['m'] for e in r['events'] if e['kind']=='finished' and e.get('cat')=='army' and e.get('team',0)==0 and e['frame']<=m*1800)
    out['gat7']=sum(1 for e in r['events'] if e['kind']=='finished' and e['name']=='corgator' and e['frame']<=7*1800)
    bl=[l for _,l in r['log'] if '[BILL]' in l]; out['bill']=float(re.search(r'paid (\d+)',bl[-1])[1]); out['owed']=max([float(re.search(r'owed m (\d+)',l)[1]) for l in bl[-3:]])
    out['bill7']=float(re.search(r'paid (\d+)',bl[6])[1])
    return k,seed,out
if __name__=='__main__':
    ks=sys.argv[2].split(',') if len(sys.argv)>2 else list(V); seeds=es.parse_seeds(sys.argv[1])
    res={}
    with ProcessPoolExecutor(6) as ex:
        for k,s,o in ex.map(job,[(k,s) for s in seeds for k in ks]): res.setdefault(k,{})[s]=o
    json.dump(res,open(os.path.join('ecosim','runs','price_%s.json'%sys.argv[1]),'w'))
    for k in ks:
        g=[o for o in res[k].values() if 'crash' not in o]
        if not g: print(k,res[k]); continue
        print(f'{k:12}',{q:round(st.mean(o[q] for o in g)) for q in g[0]})
