"""The watching widget itself (spectator_phi/gui_ground_maps.lua), played over a fogged recording from its start without the engine, each side seeing what it saw; its own draw calls as pictures.
python .../widget_shots.py <infolog> <out folder> <m:ss>:<side>:<map>[:all][:ground][:nopanel] ...     (map = control raid front air trust value)"""
import sys,os,math; sys.path.insert(0,os.path.dirname(os.path.abspath(__file__)))
from know import *
import lupa.luajit21 as LU, time
from PIL import Image, ImageDraw, ImageFont
P_,OUT=sys.argv[1:3]; J=[]
for a in sys.argv[3:]: q=a.split(':'); J.append(((int(q[0])*60+int(q[1]))*30,int(q[2]),q[3],q[4:],a.replace(':','_')))
J.sort(key=lambda j:j[0]); U,B=R.load(P_); SE=[see(P_,s) for s in(0,1)]; K3=sorted(U); VX,VY=1500,1130; X0z,Z0z,X1z=900,1500,12000; k=VX/(X1z-X0z); w2s=lambda x,z:((x-X0z)*k,(z-Z0z)*k)
lua=LU.LuaRuntime(encoding='latin1'); lt=lua.table_from; g=lua.globals(); st={'c':(1,1,1,1),'v':[],'m':None}; ops=[]
col=lambda c=None:tuple(int(255*max(0,min(1,q))) for q in(c or st['c']))
def color(*a): st['c']=tuple(a)+((1,) if len(a)==3 else ())
def begin(m): st['m'],st['v']=m,[]
def vertex(x,y,z): st['v'].append((w2s(x,z),col()))
def end():
    v=st['v']; m=st['m']
    if m==7:
        for i in range(0,len(v)-3,4): ops.append(('q',v[i][0],v[i+2][0],v[i][1]))
    elif m==1:
        for i in range(0,len(v)-1,2): ops.append(('l',[v[i][0],v[i+1][0]],v[i][1],2))
    elif v: ops.append(('l',[p for p,_ in v],v[0][1],5))
g.PY=lt(dict(color=color,vertex=vertex,begin=begin,fin=end,circle=lambda x,y,z,r,n:ops.append(('c',w2s(x,z),r*k,col())),rect=lambda a,b,c,d:ops.append(('r',(a,VY-d,c,VY-b),col())),text=lambda s,x,y,z,o='':ops.append(('t',s,x,y,z,o,col()))))
g.VX,g.VY,g.X0,g.Z0,g.KK=VX,VY,X0z,Z0z,k
W,put=lua.execute(r'''
widget = {}; WG = {}; Game = { mapSizeX = 12288, mapSizeZ = 12288 }; widgetHandler = { RemoveWidget = function() print("removed") end }
local D = dofile("ecosim/unitdefs.lua"); UnitDefs, WeaponDefs = {}, D.weapons; local byName = {}; for _, w in pairs(WeaponDefs) do if w.name:find("lyzer") then w.paralyzer = true end end   -- (the dump has no paralyzer field, the engine has)
for _, d in pairs(D.units) do UnitDefs[d.id] = d; byName[d.name] = d end
VFS = { Include = function(p) return dofile("bar_framework/" .. p:match("[^/]+$")) end }
local cur = { f = 0, pos = {}, teams = { [0] = {}, [1] = {} }, all = {}, seen = { [0] = {}, [1] = {} }, see = {} }
local function Bit(s, x, z) if not s then return false end return s:byte(math.max(0, math.min(47, math.floor(z / 256))) * 48 + math.max(0, math.min(47, math.floor(x / 256))) + 1) == 49 end
Spring = { Echo = print, GetSpectatingState = function() return true, true end, GetViewGeometry = function() return VX, VY end, GetGaiaTeamID = function() return 2 end, GetTeamAllyTeamID = function(t) return t end, GetMyAllyTeamID = function() return 0 end,
  GetAllyTeamList = function() return { 0, 1, 2 } end, GetTeamList = function(a) return a and { a } or { 0, 1, 2 } end, GetTeamInfo = function(t) return t, t, false, false, "cortex", t end, GetPlayerInfo = function(p) return p == 0 and "our bot" or "Blitz bot" end,
  GetTeamUnits = function(t) return cur.teams[t] or {} end, GetAllUnits = function() return cur.all end, GetUnitAllyTeam = function(u) return cur.pos[u] and cur.pos[u][1] end, GetUnitDefID = function(u) local q = cur.pos[u]; return q and byName[q[2]] and byName[q[2]].id end,
  GetUnitPosition = function(u) local q = cur.pos[u]; if q then return q[3], 0, q[4] end end, GetUnitLosState = function(u, a) local s = cur.seen[a][u]; return { los = s == 1, radar = s ~= nil, typed = s == 1 } end,
  GetAllFeatures = function() local o = {}; for i = 1, #(cur.wreck or {}) do o[i] = i end return o end, GetFeatureResources = function(i) return cur.wreck[i][3] end, GetFeaturePosition = function(i) return cur.wreck[i][1], 0, cur.wreck[i][2] end,
  GetUnitIsBeingBuilt = function() return false end, GetUnitIsStunned = function() return false end, IsPosInLos = function(x, _, z, a) return Bit(cur.see[a * 2], x, z) end, IsPosInRadar = function(x, _, z, a) return Bit(cur.see[a * 2 + 1], x, z) end,
  GetGroundHeight = function() return 0 end, GetGameFrame = function() return cur.f end, GetGameSpeed = function() return 1 end, GetTimer = os.clock, DiffTimers = function() return 0 end, IsSphereInView = function() return true end,
  GetTeamStartPosition = function(t) if t == 0 then return 3058, 0, 6431 end return 9230, 0, 5857 end, WorldToScreenCoords = function(x, y, z) return (x - X0) * KK, VY - (z - Z0) * KK end, GetMouseState = function() return 0, 0 end }
GL = { LINE_STRIP = 3, QUADS = 7, LINES = 1 }
gl = { Color = function(...) PY.color(...) end, Vertex = function(x, y, z) PY.vertex(x, y, z) end, Rect = PY.rect, Text = PY.text, DeleteList = function() end, CreateList = function(fn, ...) local a = { ... }; return function() fn(unpack(a)) end end, CallList = function(l) l() end,
  BeginEnd = function(m, fn, ...) PY.begin(m); fn(...); PY.fin() end, DepthTest = function() end, Texture = function() end, Blending = function() end, LineWidth = function() end, DrawGroundCircle = PY.circle }
dofile("spectator_phi/gui_ground_maps.lua"); widget:Initialize()
return widget, function(f, rows, s0, s1, l0, r0, l1, r1, wreck)
  cur.wreck = wreck or cur.wreck
  local old = cur.pos; cur.f, cur.pos, cur.teams, cur.all, cur.seen = f, {}, { [0] = {}, [1] = {} }, {}, { [0] = s0, [1] = s1 }; if l0 then cur.see = { [0] = l0, r0, l1, r1 } end
  for i = 1, #rows do local q = rows[i]; if byName[q[3]] then cur.pos[q[1]] = { q[2], q[3], q[4], q[5] }; if not old[q[1]] and f > 30 and widget.UnitFinished then widget:UnitFinished(q[1], byName[q[3]].id, q[2]) end; cur.all[#cur.all + 1] = q[1]; table.insert(cur.teams[q[2]], q[1]) end end
  for u in pairs(old) do if not cur.pos[u] then widget:UnitDestroyed(u) end end
end''')
WK={}
for l in open(P_,errors='replace'):
    i=l.find('[PW]')
    if i>=0: q=l[i+5:].split(' ',1); WK[int(q[0])]=[[float(a)*400+200,float(b)*400+200,float(m)] for a,b,m in (c.split(':') for c in (q[1].strip().split(';') if len(q)>1 else []) if c)]
BL=[(int(u),q) for u,q in B.items()]; bits=lambda a:''.join('1' if q else '0' for q in a.ravel()).encode(); tm=0; n=0
def shot(j):
    f,s,m,o,name=j; ops.clear(); W.TextCommand(W,'groundmap '+m); lb=lua.eval('function(w, s, all, ground) local function S(q) for i = 1, 40 do local n, v = debug.getupvalue(w.TextCommand, i); if n == q then return i end end end; debug.setupvalue(w.TextCommand, S("side"), s + 1); debug.setupvalue(w.TextCommand, S("fog"), not all); debug.setupvalue(w.TextCommand, S("withAir"), not ground) end'); lb(W,s,'all' in o,'ground' in o); W.TextCommand(W,'groundmap '+m)
    for _ in range(3): W.Update(W)
    W.DrawWorldPreUnit(W); world=list(ops); ops.clear(); W.DrawScreen(W); hud=list(ops); im=Image.new('RGB',(VX,VY),'#77736a')
    def paint(L):
        nonlocal im; o_=Image.new('RGBA',im.size,(0,0,0,0)); d=ImageDraw.Draw(o_)
        for q in L:
            if q[0]=='q': d.rectangle((*q[1],*q[2]),fill=q[3])
            elif q[0]=='l': d.line(q[1],fill=q[2],width=q[3])
            elif q[0]=='c': (x,y),r=q[1],q[2]; d.ellipse((x-r,y-r,x+r,y+r),outline=q[3],width=2)
            elif q[0]=='r': d.rectangle(q[1],fill=q[2])
            else:
                _,t,x,y,z,a,c=q
                if isinstance(t,bytes): t=t.decode('latin1')
                if t and ord(t[0])==255: c=tuple(ord(v) for v in t[1:4])+(255,); t=t[4:]
                F=ImageFont.truetype('arial.ttf',int(z*1.05)); wd=d.textlength(t,font=F); d.text((x-(wd/2 if 'c' in a else 0),VY-y-z*.85),t,font=F,fill=c,stroke_width=2,stroke_fill=(0,0,0,255))
        im=Image.alpha_composite(im.convert('RGBA'),o_).convert('RGB')
    paint(world); d=ImageDraw.Draw(im); g_=min(K3,key=lambda q:abs(q-f)); se=SE[s][0]; vis={u for h in se if abs(h-g_)<=45 for u in se[h]}
    for u,q in BL:
        if q[0]<=f<q[1]: x,y=w2s(q[4],q[5]); d.rectangle((x-2,y-2,x+2,y+2),fill='#aebeff' if q[2]==0 else '#f0b0a8')
    for t in(0,1):
        for u,v in U[g_][t].items():
            x,y=w2s(v[1],v[2]); c='#4da3ff' if t==0 else '#ff3b2e'; hid=t!=s and int(u) not in vis
            if Q.tank(v[0]): r=7; d.polygon([(x,y-r),(x+r,y),(x,y+r),(x-r,y)],fill=None if hid else c,outline=c if hid else 'black')
            elif v[0] in('corbw','corveng','corvamp'): d.polygon([(x,y-6),(x+5,y+5),(x-5,y+5)],fill=c if not hid else None,outline='white' if not hid else c)
            elif v[0]=='corfink': d.ellipse((x-6,y-6,x+6,y+6),fill='#ffe23b' if t==0 else c,outline='black')
    if 'nopanel' in o: i=max([k for k,q in enumerate(hud) if q[0]=='t' and q[1] in('GROUND MAP',b'GROUND MAP')] or [0]); hud=[q for q in hud[:i] if q[0]=='t']      # (only what lies on the map)
    if TR:                                             # TRACK=<json {ids, way}>: a ring round the group, and the way it took after
        q=[w2s(*U[g_][s][u][1:]) for u in U[g_][s] if int(u) in TR['ids']]; w=[w2s(x,z) for h,x,z in TR['way'] if h>=f]
        if q: cx,cy=np.median([a for a,_ in q]),np.median([b for _,b in q]); d.ellipse((cx-62,cy-62,cx+62,cy+62),outline='white',width=4)
        for a,b in list(zip(w,w[1:]))[::2]: d.line((a,b),fill='white',width=4)
    paint(hud); d=ImageDraw.Draw(im); d.rectangle((0,0,VX,34),fill='#222222'); d.text((8,5),'%d:%02d  %s map, %s view%s     diamond: tank, triangle: Shuriken / fighter, yellow dot: our air scout, hollow: not seen by this side'%(f//1800,f//30%60,m.upper(),('our','their')[s],', everything' if 'all' in o else ''),fill='white',font=ImageFont.truetype('arial.ttf',19)); im.save(OUT+'/'+name+'.png'); print(name)
TR=__import__('json').load(open(os.environ['TRACK'])) if os.environ.get('TRACK') else None
ji=0
for f in range(0,J[-1][0]+91,30):
    g3=f-f%90
    if g3 not in U: continue
    rows=[lt([int(u),t,v[0],float(v[1]),float(v[2])]) for t in(0,1) for u,v in U[g3][t].items()]+[lt([u,q[2],q[3],float(q[4]),float(q[5])]) for u,q in BL if q[0]<=f<q[1]]
    sn=[]
    for s in(0,1):
        se=SE[s][0].get(f,{}); d={u:2 if q[0]=='?' else 1 for u,q in se.items()}; l=SE[s][1].get(g3)
        if l is not None:
            for u,q in BL:
                if q[2]==1-s and q[0]<=f<q[1] and l[0][min(47,int(q[5]//256)),min(47,int(q[4]//256))]: d[u]=1
        sn.append(lt(d))
    v=[bits(SE[s][1][g3][i]) for s in(0,1) for i in(0,1)] if g3 in SE[0][1] and g3 in SE[1][1] and f==g3 else [None]*4; put(f,lt(rows),*sn,*v,lt([lt(w) for w in WK[f]]) if f in WK else None); t0=time.perf_counter(); W.GameFrame(W,f); W.Update(W); W.Update(W); tm+=time.perf_counter()-t0; n+=1
    while ji<len(J) and J[ji][0]<=f: shot(J[ji]); ji+=1
print('%.1f ms a game second (LuaJIT)'%(1e3*tm/max(1,n)))
