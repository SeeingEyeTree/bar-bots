"""How often is the Air map's colour wrong when it is made from what a side has scouted?  The widget itself over the recordings, "What they know" v "Everything", every minute from 6:00.  (#351)
python .../air_widget_wrong.py <folder with fog*/>   (12 recordings, one process each)"""
import sys,os,glob,subprocess,json,collections; HERE=os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0,HERE)
if sys.argv[1]!='one':
    from concurrent.futures import ThreadPoolExecutor
    from air_known_map import games
    G=games(sys.argv[1]); G=G[::max(1,len(G)//12)][:12]
    def run(p): r=subprocess.run([sys.executable,os.path.abspath(__file__),'one',p],capture_output=True,text=True); return [json.loads(l[4:]) for l in r.stdout.splitlines() if l.startswith('ROW ')] or print(p,r.stderr[-300:]) or []
    with ThreadPoolExecutor(6) as ex: Z=sum(ex.map(run,G),[])
    c=collections.Counter()
    for r in Z:
        for k,n in r.items(): c[k]+=n
    N={'1':'blue','r':'red','0':'grey','-1':'orange'}; print(len(Z),'maps of',len(G),'games')
    for k in N:
        for u,un in(('s','sure'),('u','purple line')):
            t={q:c[k+u+q] for q in N}; n=sum(t.values()); print('  says %-6s %-11s %6d squares: '%(N[k],un,n),'  '.join('%s %.0f%%'%(N[q],100*v/max(1,n)) for q,v in t.items()))
    sys.exit()
src=open(HERE+'/widget_shots.py',encoding='utf8').read().split('def shot(j):'); sys.argv=['x',sys.argv[2],'.','6:00:0:air']; J_=[(f*1800,s) for f in range(6,16) for s in(0,1)]
exec(src[0]); J[:]=[(f,s,'air',[],'') for f,s in J_ if f+90<=K3[-1]]
get=lua.eval('''function(w, s, all) local function S(fn, q) for i = 1, 60 do local n, v = debug.getupvalue(fn, i); if n == q then return i, v end end end
  w:TextCommand("groundmap air"); debug.setupvalue(w.TextCommand, S(w.TextCommand, "side"), s + 1); debug.setupvalue(w.TextCommand, S(w.TextCommand, "fog"), not all); w:TextCommand("groundmap air")
  for _ = 1, 3 do w:Update() end
  local _, r = S(w.DrawWorldPreUnit, "result"); local o = {}; for c, v in ipairs(r.cells) do o[c] = (v.shut and "r" or tostring(v.side)) .. (v.unsure and "u" or "s") end return table.concat(o, " ") end''')
def shot(j):
    a,b=(get(W,j[1],q).split() for q in(False,True)); print('ROW '+json.dumps(collections.Counter(x+y[:-1] for x,y in zip(a,b))))
exec('ji=0\n'+src[1].split('\nji=0\n')[1])
