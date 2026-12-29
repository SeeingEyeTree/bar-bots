-- Four maps on the panel (user 2026-12-27: "control, air, go, front should be kept with trust informing all of them and telling where to scout"); trust, raid and value are still there as commands
-- gui_ground_maps.lua -- draws the CONTROL, RAID, FRONT, AIR, TRUST, VALUE or GO map on the ground while you watch a replay or spectate (ground_math.lua, ground_doubt.lua; study knowledge/learning/studies/2026-12-26_paths_to_value.md).
-- Panel (drag it by its title): which map, for which side, and whether the side's own scouting counts or everything.   Also: /luaui groundmap control | raid | front | air | trust | value | go | marks | off | next | side | fog | ground | growth | stands | reclaim
-- AIR = can this side kill everything there that would kill its air?  Fighters now (within 1,700, a T1 fighter's 6 s) and soon (20 s), + what the air labs add; a T2 fighter = 1.8; AA on the ground counts as fighters, unless the other side's Shurikens and Wasps can stop it.  Red = our fighters hold it, but the AA cannot be stopped.  At each group of theirs: S = Shurikens that can be there / needed to stop it alone, W = Wasps in time / needed to kill it before it can be 1,300 from our eco; rings = their AA, the same numbers.   CONTROL counts the air too (button: ground only)
-- TRUST = the chance that a raid (about 4 tanks) of theirs is there and the side does not see it.   Purple squares on the other maps = the same, 35% or more: do not believe the map there   (study 2026-12-26_air_and_trust_maps.md)
-- VALUE, Growth = where each side's growth comes from (its constructors, the eco of the last minute): stop theirs, guard ours.   Stands there = what is worth fighting over by price: brighter = closer to more of it, as a share of what each side has.  Blue: ours, orange: theirs, green: wrecks (and those a fight is about to leave)   (study 2026-12-27_what_is_worth_fighting_over.md)
-- GO = Growth x Raid, both ways: which of their growing places a party of ours can reach and stay at (go), which of ours theirs can (guard)   (#357)
-- RAID: the enemy's labs are not counted (#339, #354: counted, 3 of the user's 41 raids were open, 23 without); amber = their Shurikens could stop the raid there (such raids lost 92% instead of 52%)
-- FRONT = what the tanks out in front (over 1300 from the eco) shut off: blue = they are there before a raid can be, red = the raid is first, yellow = its quickest ways in and what the front costs it.   /luaui groundmap 16 = for a raid of 16
-- RAID with units selected = the map for just those units; with nothing selected = the best of all groups of units that can dive.
-- Knowledge is remembered from the moment the widget runs (map_clock.lua, both sides), so let it run from the start of the replay, in the full view (viewing one side, only that side's is kept up).   Install: spectator_phi/install_ground_maps.ps1
local widget = widget
function widget:GetInfo()
    return { name = "Ground Maps", desc = "Watching a replay: draws who can hold the ground (control) or where a raid can go, on the ground", author = "bar-bots", date = "2026", license = "GNU GPL, v3 or later", layer = 50, enabled = true }
end

local DIR = "LuaUI/Widgets/ground_maps/"
local GM, UQ, MC, GP, GD, NC
local floor, max, min, sqrt = math.floor, math.max, math.min, math.sqrt
local BUDGET = 0.003                                          -- seconds of work a drawn frame
local mode, fog, side = "control", true, 1                    -- side = index in sides
local sides, clocks, doubts, counts, G = {}, {}, {}, {}, nil
local worth, born = "growth", {}                               -- the Value map: "growth" (where each side's growth comes from) | "stands" (what is there) | "wrecks" (that + reclaim);   born = when a building was finished
local RAID = { BUDGET = 1.2, PER_M = 0.77, BOTH_S = 16, THERE_K = 1.0, NANO = 0, FULL = 0 }      -- the raid map as the test bot has it, its caution apart (THERE_K 0.6 there); this widget's copy of ground_math only
local marks = true                                             -- trust on every map: purple squares, where a group was lost, where to scout
local withAir, DOUBT = true, 0.35                              -- control counts the air; from this chance on a place is marked on the other maps
local djob, dnext                                             -- the trust sums, both sides in turn
local job, result, dirty, t0 = nil, nil, true, nil
local list, drawn
local selected = {}
local px, py, vsx, vsy = 20, nil, 0, 0
local drag

-- ---------------------------------------------------------------- what stands where (ground_picture.lua, the bots' own)
local function Ours(ally) return GP.Ours(Spring.GetTeamList(ally)) end
local function Theirs(s)
    if fog then return GP.Known(clocks[s]) end
    local teams = {}
    for o, S in ipairs(sides) do if o ~= s then for _, t in ipairs(Spring.GetTeamList(S.ally)) do teams[#teams + 1] = t end end end
    return GP.Known(nil, teams)
end

-- Viewing one side only (not the full view), the engine answers for that side alone and raises an error for the other: the map is that side's then, and the other side's memory waits.
local function Full() local _, full = Spring.GetSpectatingState(); return full end
local function Sees(s) return Full() or sides[s].ally == Spring.GetMyAllyTeamID() end

-- ---------------------------------------------------------------- the work, a few ms a drawn frame
local function Tick() if Spring.DiffTimers(Spring.GetTimer(), t0) > BUDGET then coroutine.yield() end end
local function T2(list) local n = 0; for _, u in ipairs(list) do if (u[4] or 1) > 1 then n = n + 1 end end return n end      -- (fighters of theirs that count for more than one)
local function Work(want, s, frame)
    local own, nanos = Ours(sides[s].ally)
    local pic, blds, cons = Theirs(s)
    local R = { mode = want, side = s, fog = fog, frame = frame }
    local mine, theirs, more
    if want == "air" or (want == "control" or want == "raid" or want == "go") and withAir then
        local other = {}
        if not fog then for o, S in ipairs(sides) do if o ~= s then for _, t in ipairs(Spring.GetTeamList(S.ally)) do other[#other + 1] = t end end end end
        mine = GP.Air(nil, Spring.GetTeamList(sides[s].ally))
        if fog then                                                       -- what the side knows of, and the most there may be
            local hx, hz, n = 0, 0, #blds
            for _, b in ipairs(blds) do hx, hz = hx + b[1] / n, hz + b[2] / n end
            if n == 0 then for o, S in ipairs(sides) do if o ~= s then local x, _, z = Spring.GetTeamStartPosition(Spring.GetTeamList(S.ally)[1]); hx, hz = x or 0, z or 0 end end end
            theirs, more = counts[s].Air(frame, hx, hz)
        else theirs = GP.Air(nil, other) end
    end
    local function Stops(a, b) return a and b and function(x, z, n) return GM.AirAt(a, b, x, z).b / GM.A.WORTH >= GM.AIM.STUN * n end or nil end      -- (a goes in, b's Shurikens that get through: enough for n tanks?)
    local function Values()
        local other = {}
        for o, S in ipairs(sides) do if o ~= s then for _, t in ipairs(Spring.GetTeamList(S.ally)) do other[#other + 1] = t end end end
        return GP.Worth(nil, Spring.GetTeamList(sides[s].ally), born, frame), fog and GP.Worth(clocks[s], nil, born, frame) or GP.Worth(nil, other, born, frame)
    end
    local D = doubts[s]
    if fog and D.hidden or want == "trust" then R.doubt = {}; for c = 1, G.n do R.doubt[c] = D.hidden and D.Chance(D.hidden[c]) or 0 end end
    if R.doubt then                                                       -- (what is lost and where to look: on every map)
        local lost, known = GP.Lost(clocks[s])
        local w = 0
        for _, u in ipairs(lost) do w = w + u[7] end
        local all = max(1, known + D.unW)
        R.know, R.lost, R.new, R.gone = (known - w) / all, w / all, D.unW / all, {}
        for _, g in ipairs(D.groups) do if g.n >= 2 then R.gone[#R.gone + 1] = { x = g.x, z = g.z, n = g.n, s = (frame - g.f) / 30 } end end
        local bs = {}
        R.peaks = {}                                                      -- the places to look: the highest first, 1500 apart, not beside their labs
        for c = 1, G.n do if R.doubt[c] >= 0.1 then bs[#bs + 1] = c end end
        table.sort(bs, function(p, q) if R.doubt[p] ~= R.doubt[q] then return R.doubt[p] > R.doubt[q] end return p < q end)
        for _, c in ipairs(bs) do
            local x, z = GM.Centre(G, c)
            local near, home = false, false
            for _, q in ipairs(R.peaks) do if (q.x - x) ^ 2 + (q.z - z) ^ 2 < 1500 ^ 2 then near = true end end
            for _, l in ipairs(pic.labs) do if (l[1] - x) ^ 2 + (l[2] - z) ^ 2 < 1500 ^ 2 then home = true end end
            if not near and #R.peaks < 8 then R.peaks[#R.peaks + 1] = { x = x, z = z, p = R.doubt[c], home = home } end
        end
        Tick()
    end
    if want == "front" then
        local _, eco = GP.Known(nil, Spring.GetTeamList(sides[s].ally))
        R.front = GM.Front(G, pic, own, eco, Tick); R.cells = R.front.cells
        if fog and D.hidden then                                          -- the same, if a raid comes from where they may be unseen
            pic.Hid = function(w) local o = {}; for c = 1, G.n do if D.Chance(D.hidden[c], w) >= DOUBT then local x, z = GM.Centre(G, c); o[#o + 1] = { x, z } end end return o end
            R.maybe = GM.Front(G, pic, own, eco, Tick)
        end
    elseif want == "air" then local _, eco = GP.Known(nil, Spring.GetTeamList(sides[s].ally)); R.air = GM.Air(G, mine, theirs, pic.mv, Tick, more, eco); R.cells = R.air.cells; R.n = { #mine.sh, #mine.fig, #theirs.sh, #theirs.fig, #theirs.aa, #mine.labs, #theirs.labs, #mine.wasp, #theirs.wasp }; R.t2 = { T2(mine.fig), more and counts[s].t2 or T2(theirs.fig) }; if more then local n = counts[s].n; R.most = { n.sh[2], n.fig[2], n.aa[2], n.labs[2] } end
    elseif want == "trust" then
        R.cells = R.doubt
        Tick()
    elseif want == "value" then
        local a, b = Values()
        Tick()
        R.worth = worth
        if worth == "growth" then R.growth = GM.Growth(G, a, b, Tick); R.cells = R.growth.cells; result = R; return end
        local heaps = worth == "wrecks" and GP.Heaps() or nil
        Tick()
        R.value = GM.Value(G, a, b, heaps, Tick); R.cells = R.value.cells
        R.total, R.wrecks = { a.total, b.total }, 0
        for _, h in ipairs(heaps or {}) do R.wrecks = R.wrecks + h[3] end
    elseif want == "control" then R.cells = GM.Control(G, pic, own, nanos, Tick, mine, theirs)
    elseif want == "go" then
        local function Side(pc, units) local g = GM.Parties(units, GM.AIM.N); local _, r = GM.Raid(G, pc, g, Tick); return { groups = g, res = r } end
        local a, b = Values()
        Tick()
        local gr = GM.Growth(G, a, b, Tick)
        local pick, rest = {}, {}
        for _, u in ipairs(own) do if selected[u[7]] then pick[#pick + 1] = u else rest[#rest + 1] = u end end
        local us
        if #pick > 0 then
            local g = { { units = pick, rest = rest, n = #pick } }
            local _, r = GM.Raid(G, pic, g, Tick)
            us = { groups = g, res = r }; R.picked = #pick
        else us = Side(pic, own) end
        local them = Side((GP.Known(nil, Spring.GetTeamList(sides[s].ally))), pic.mv)      -- (theirs: what the side knows of)
        us.air, them.air = Stops(mine, theirs), Stops(theirs, mine)
        R.go = GM.Aims(G, gr, us, them, Tick); R.cells = R.go.reach; R.spots = {}
        for _, q in ipairs(gr.spots) do                                      -- (the growing places that are shut: named small)
            local near = false
            for _, k in ipairs({ "go", "guard" }) do for _, w in ipairs(R.go[k]) do if (w.x - q.x) ^ 2 + (w.z - q.z) ^ 2 < 1000 ^ 2 then near = true end end end
            if not near and (q.side == "b" or q.v >= 0.1) then R.spots[#R.spots + 1] = q end
        end
        for _, k in ipairs({ "go", "guard" }) do local q = R.go[k][1]; if q then R.go[k .. "way"] = GM.Way(G, q.r, q.cell) end end
    else
        local pick, rest, groups = {}, {}, nil
        for _, u in ipairs(own) do if selected[u[7]] then pick[#pick + 1] = u else rest[#rest + 1] = u end end
        if #pick > 0 then groups = { { units = pick, rest = rest, n = #pick } }; R.picked = #pick else groups = GM.Parties(own) end
        local own
        R.cells, own = GM.Raid(G, pic, groups, Tick)
        local stops = Stops(mine, theirs)
        R.warn = {}
        for c = 1, stops and G.n or 0 do if R.cells[c] >= 3 then                 -- (open to a party their Shurikens can stop there, and to none they cannot)
            local x, z = GM.Centre(G, c)
            local safe = false
            for q, r in ipairs(own) do if not safe and r.arr[c] < math.huge and r.shut[c] - r.arr[c] >= 3 and not stops(x, z, groups[q].n) then safe = true end end
            R.warn[c] = not safe
            Tick()
        end end
        GM.Edges(blds, Tick)
        local all, at = {}, {}
        for q, g in ipairs(groups) do
            local m = 0
            for _, u in ipairs(g.units) do m = m + u[4] end
            for i, c in ipairs(GM.Places(G, own[q], m, blds, cons, Tick)) do if i <= 3 then c.r = own[q]; c.air = stops ~= nil and stops(c.x, c.z, groups[q].n); all[#all + 1] = c end end
        end
        table.sort(all, function(p, q) if p.s ~= q.s then return p.s > q.s end return p.key < q.key end)
        for _, c in ipairs(all) do if not at[c.key] and #at < 6 then at[c.key] = true; at[#at + 1] = c end end      -- (a place more than one group could have: the best of them)
        R.places = at
        if at[1] then R.way = GM.Way(G, at[1].r, at[1].cell) end
    end
    result = R
end
local function Start()
    if job or mode == "off" or not sides[side] then return end
    local f = Spring.GetGameFrame()
    if not dirty and result and f - result.frame < 30 and f >= result.frame then return end
    dirty = false
    local m, s = mode, side
    job = coroutine.create(function() Work(m, s, f) end)
end
function widget:Update()
    if sides[side] and not Sees(side) then
        for s = 1, #sides do if Sees(s) then side, dirty, job = s, true, nil end end
        if not Sees(side) then return end
    end
    if djob then
        t0 = Spring.GetTimer()
        local ok, err = coroutine.resume(djob)
        if not ok then Spring.Echo("[GroundMaps] trust error: " .. tostring(err)) end
        if not ok or coroutine.status(djob) == "dead" then djob = nil end
    end
    Start()
    if not job then return end
    t0 = Spring.GetTimer()
    local ok, err = coroutine.resume(job)
    if not ok then Spring.Echo("[GroundMaps] error: " .. tostring(err)); mode, job = "off", nil; return end
    if coroutine.status(job) == "dead" then job = nil end
end
local function Reset() dirty = true; job = nil end
-- the trust sums of one side: every 3 s of the game, or as often as there is time for
local function Doubt(s, f)
    local ally, D = sides[s].ally, doubts[s]
    local lost, known = GP.Lost(clocks[s])
    local pic = GP.Known(clocks[s])
    local labs = pic.labs
    if #labs == 0 then for o, S in ipairs(sides) do if o ~= s then for _, t in ipairs(Spring.GetTeamList(S.ally)) do local x, _, z = Spring.GetTeamStartPosition(t); if x and x > 0 then labs[#labs + 1] = { x, z } end end end end end
    local hx, hz = 0, 0
    local _, eco = GP.Known(nil, Spring.GetTeamList(ally))
    if #eco == 0 then hx, _, hz = Spring.GetTeamStartPosition(Spring.GetTeamList(ally)[1]) else for _, b in ipairs(eco) do hx, hz = hx + b[1] / #eco, hz + b[2] / #eco end end
    if #labs == 0 or not hx then return end
    local Los, Rad, H = Spring.IsPosInLos, Spring.IsPosInRadar, Spring.GetGroundHeight
    D.Step(f, lost, known, labs, function(x, z) if not Sees(s) then return false end local y = H(x, z) or 0; return Los(x, y, z, ally) or Rad(x, y, z, ally) end, hx, hz, Tick)
end

function widget:GameFrame(f)
    local speed = Spring.GetGameSpeed() or 1
    if f % (30 * max(1, min(3, math.ceil(speed / 5)))) ~= 0 then return end
    for s = 1, #sides do if Sees(s) then clocks[s].Step(f); counts[s].Step(clocks[s], f) end end
    if not djob then                                                      -- (whichever side waits longest)
        local s
        for q = 1, #sides do local w = f - (doubts[q].f or -1e9); if Sees(q) and w >= 90 and (not s or w > f - (doubts[s].f or -1e9)) then s = q end end
        if s then djob = coroutine.create(function() Doubt(s, f) end) end
    end
end
function widget:UnitFinished(u, def) if GP and GP.Kind(def).what == "eco" then born[u] = Spring.GetGameFrame() end end
function widget:UnitDestroyed(u) born[u] = nil; for s = 1, #sides do clocks[s].Dead(u); counts[s].Dead(u, Spring.GetGameFrame()) end end
function widget:SelectionChanged(sel)
    selected = {}
    for _, u in ipairs(sel or {}) do selected[u] = true end
    if mode == "raid" or mode == "go" then Reset() end
end

-- ---------------------------------------------------------------- drawing
local function Colour(R, c)
    local v = R.cells[c]
    if R.mode == "front" then
        if v == 0 then return 0.3, 0.35, 0.7, 0.18 elseif v == 3 then return 0, 0, 0, 0.35 elseif v == 2 then return 0.85, 0.2, 0.15, 0.26 end
        return 0.1, 0.45, 1, 0.2 + 0.25 * min(1, R.front.lead[c] / 20)
    end
    if R.go then
        if v == 0 then return 0, 0, 0, 0.42 elseif v == 1 then return 0.1, 0.8, 0.1, 0.13 elseif v == 2 then return 0.9, 0.1, 0.05, 0.16 end
        return 0.5, 0.5, 0.5, 0.05
    end
    if R.growth then
        local s = v.a + v.b
        if s < 0.01 then return 0, 0, 0, 0.3 end
        return (0.1 * v.a + v.b) / s, (0.45 * v.a + 0.5 * v.b) / s, (v.a + 0.05 * v.b) / s, 0.05 + 0.4 * min(1, s / 0.7) ^ 0.8
    end
    if R.mode == "value" then                                              -- (the colour: whose; how strong: how much is near)
        local s = v.a + v.b + v.r
        if s < 0.004 then return 0, 0, 0, 0.3 end
        return (0.1 * v.a + v.b + 0.2 * v.r) / s, (0.45 * v.a + 0.5 * v.b + 0.95 * v.r) / s, (v.a + 0.05 * v.b + 0.2 * v.r) / s, 0.05 + 0.33 * min(1, s / 0.6) ^ 0.7
    end
    if R.mode == "trust" then return 0.62, 0.15, 0.9, v < 0.02 and 0 or 0.1 + 0.55 * v end
    if R.mode == "air" then
        local a = math.abs(v.tone)
        if v.shut then return 0.95, 0.05, 0.1, 0.34 elseif v.f + v.g + v.aa + v.aa2 < 0.5 then return 0, 0, 0, 0.35 elseif v.side == 0 then return 0.75, 0.75, 0.75, 0.14 elseif v.tone > 0 then return 0.05, 0.75, 0.85, 0.08 + 0.32 * a end
        return 1, 0.5, 0.05, 0.08 + 0.36 * a
    end
    if R.mode == "control" then
        if v.far then return 0, 0, 0, 0.45 end
        local a = math.abs(v.tone)
        if v.tone > 0 then return 0.1, 0.8, 0.1, 0.08 + 0.34 * a end
        return 0.9, 0.1, 0.05, 0.08 + 0.38 * a
    end
    if v < 3 then return 0, 0, 0, 0.5 end
    if R.warn and R.warn[c] then return 1, 0.65, 0.05, 0.10 + 0.32 * v / 60 end
    return 0.1, 0.8, 0.1, 0.10 + 0.32 * v / 60
end
local function Squares(R)
    local C, H = GM.CELL, Spring.GetGroundHeight
    local sx, sz = Game.mapSizeX, Game.mapSizeZ
    for i = 0, G.nx - 1 do for j = 0, G.nz - 1 do
        local x0, z0 = i * C, j * C
        local x1, z1 = min(sx, x0 + C), min(sz, z0 + C)
        gl.Color(Colour(R, i * G.nz + j + 1))
        gl.Vertex(x0, max(0, H(x0, z0)) + 2, z0); gl.Vertex(x0, max(0, H(x0, z1)) + 2, z1); gl.Vertex(x1, max(0, H(x1, z1)) + 2, z1); gl.Vertex(x1, max(0, H(x1, z0)) + 2, z0)
    end end
end
local function On(R)                                          -- the Value map: what is on the tile itself, the fuller the more (0.05% .. 3% of all its side has)
    local C, H = GM.CELL, Spring.GetGroundHeight
    local function A(v) return v > 0.0005 and min(1, math.log(v / 0.0005) / 4.1) or 0 end
    local function Square(c, a)
        local x, z = GM.Centre(G, c)
        local y = max(0, H(x, z)) + 5
        gl.Vertex(x - a, y, z - a); gl.Vertex(x - a, y, z + a); gl.Vertex(x + a, y, z + a); gl.Vertex(x + a, y, z - a)
    end
    for c = 1, G.n do
        local o = R.cells[c].on
        local a, b, r = A(o.a), A(o.b), A(o.r)
        if a > 0 and a >= b then gl.Color(0.25, 0.6, 1, 0.12 + 0.6 * a); Square(c, 0.42 * C) elseif b > 0 then gl.Color(1, 0.5, 0.05, 0.12 + 0.6 * b); Square(c, 0.42 * C) end
        if r > 0 then gl.Color(0.15, 1, 0.25, 0.35 + 0.6 * r); Square(c, (0.14 + 0.24 * r) * C) end
    end
end
local function Grow(R, hard)                                  -- the Growth view: the share of its side's growth that comes from the tile (1% .. 15%)
    local C, H = GM.CELL, Spring.GetGroundHeight
    for c = 1, G.n do
        local o = R.cells[c].on
        for k = 1, 2 do
            local v, h = k == 1 and o.a or o.b, k == 2 and o.hardb or false
            if v > 0.004 and h == hard then
                local x, z = GM.Centre(G, c)
                local y, a = max(0, H(x, z)) + 5, 0.42 * C
                if k == 1 then gl.Color(0.25, 0.6, 1, min(0.85, 0.2 + 5 * v)) else gl.Color(1, 0.5, 0.05, min(0.9, 0.2 + 5 * v)) end
                if hard then
                    gl.Vertex(x - a, y, z - a); gl.Vertex(x + a, y, z - a); gl.Vertex(x + a, y, z - a); gl.Vertex(x + a, y, z + a)
                    gl.Vertex(x + a, y, z + a); gl.Vertex(x - a, y, z + a); gl.Vertex(x - a, y, z + a); gl.Vertex(x - a, y, z - a)
                else gl.Vertex(x - a, y, z - a); gl.Vertex(x - a, y, z + a); gl.Vertex(x + a, y, z + a); gl.Vertex(x + a, y, z - a) end
            end
        end
    end
end
local function Goals(R, shut)                                 -- the Go map: the places that grow; full = open to the other side's party, hollow = it is not
    local C, H = GM.CELL, Spring.GetGroundHeight
    for c, o in pairs(R.go.on) do
        if o.v > 0.004 and o.open ~= shut then
            local x, z = GM.Centre(G, c)
            local y, a = max(0, H(x, z)) + 5, 0.42 * C
            if shut then if o.side == "a" then gl.Color(0.35, 0.65, 1, 0.6) else gl.Color(1, 0.6, 0.2, o.hard and 0.3 or 0.6) end
            elseif o.side == "a" then gl.Color(1, 0.12, 0.1, min(0.9, 0.35 + 5 * o.v)) else gl.Color(1, 0.55, 0.05, min(0.95, 0.35 + 5 * o.v)) end
            if shut then
                gl.Vertex(x - a, y, z - a); gl.Vertex(x + a, y, z - a); gl.Vertex(x + a, y, z - a); gl.Vertex(x + a, y, z + a)
                gl.Vertex(x + a, y, z + a); gl.Vertex(x - a, y, z + a); gl.Vertex(x - a, y, z + a); gl.Vertex(x - a, y, z - a)
            else gl.Vertex(x - a, y, z - a); gl.Vertex(x - a, y, z + a); gl.Vertex(x + a, y, z + a); gl.Vertex(x + a, y, z - a) end
        end
    end
end
local function Room(R)                                        -- where a side can build next: hollow
    local C, H = GM.CELL, Spring.GetGroundHeight
    for c = 1, G.n do
        local q = R.cells[c].on.room
        if math.abs(q) > 0.0005 then
            local x, z = GM.Centre(G, c)
            local y, a = max(0, H(x, z)) + 6, 0.42 * C
            if q > 0 then gl.Color(0.55, 0.8, 1, 0.9) else gl.Color(1, 0.75, 0.35, 0.9) end
            gl.Vertex(x - a, y, z - a); gl.Vertex(x + a, y, z - a); gl.Vertex(x + a, y, z - a); gl.Vertex(x + a, y, z + a)
            gl.Vertex(x + a, y, z + a); gl.Vertex(x - a, y, z + a); gl.Vertex(x - a, y, z + a); gl.Vertex(x - a, y, z - a)
        end
    end
end
local function Marks(R)                                       -- where the side may be wrong: purple corners
    local C, H = GM.CELL, Spring.GetGroundHeight
    gl.Color(0.8, 0.3, 1, 0.95)
    for c = 1, G.n do if R.doubt[c] >= DOUBT then
        local x, z = GM.Centre(G, c)
        local y, a = max(0, H(x, z)) + 6, C / 2 - 14
        gl.Vertex(x - a, y, z - a); gl.Vertex(x + a, y, z - a); gl.Vertex(x + a, y, z - a); gl.Vertex(x + a, y, z + a)
        gl.Vertex(x + a, y, z + a); gl.Vertex(x - a, y, z + a); gl.Vertex(x - a, y, z + a); gl.Vertex(x - a, y, z - a)
    end end
end
local function Unsure(R)                                      -- the Air map: what they may have more than the side knows of would change this square
    local C, H = GM.CELL, Spring.GetGroundHeight
    gl.Color(0.85, 0.5, 1, 0.75)
    for c = 1, G.n do if R.cells[c].unsure then
        local x, z = GM.Centre(G, c)
        local y, a = max(0, H(x, z)) + 6, C / 2
        gl.Vertex(x - a, y, z + a); gl.Vertex(x + a, y, z - a)
    end end
end
local function Path(way) for _, p in ipairs(way) do gl.Vertex(p.x, max(0, Spring.GetGroundHeight(p.x, p.z)) + 8, p.z) end end
function widget:DrawWorldPreUnit()
    if mode == "off" or not result or result.mode ~= mode or result.side ~= side then return end
    if drawn ~= result then
        if list then gl.DeleteList(list) end
        list, drawn = gl.CreateList(gl.BeginEnd, GL.QUADS, Squares, result), result
    end
    gl.DepthTest(false); gl.Texture(false); gl.Blending(GL.SRC_ALPHA, GL.ONE_MINUS_SRC_ALPHA)
    gl.CallList(list)
    if mode == "air" and result.most then gl.LineWidth(2); gl.BeginEnd(GL.LINES, Unsure, result); gl.LineWidth(1)
    elseif result.go then
        gl.BeginEnd(GL.QUADS, Goals, result, false); gl.LineWidth(2); gl.BeginEnd(GL.LINES, Goals, result, true)
        gl.LineWidth(1)
    elseif result.growth then gl.BeginEnd(GL.QUADS, Grow, result, false); gl.LineWidth(2); gl.BeginEnd(GL.LINES, Grow, result, true); gl.LineWidth(1)
    elseif result.value then gl.BeginEnd(GL.QUADS, On, result); gl.LineWidth(2); gl.BeginEnd(GL.LINES, Room, result); gl.LineWidth(1)
    end
    if marks and result.doubt and mode ~= "trust" then gl.LineWidth(2); gl.BeginEnd(GL.LINES, Marks, result); gl.LineWidth(1) end
    if result.gone and (marks or mode == "trust") then
        gl.Color(1, 0.55, 1, 0.9); gl.LineWidth(2)
        for _, g in ipairs(result.gone) do gl.DrawGroundCircle(g.x, max(0, Spring.GetGroundHeight(g.x, g.z)), g.z, 180, 20) end
        gl.LineWidth(1)
    end
    if result.air then
        gl.Color(1, 1, 1, 0.8); gl.LineWidth(2)
        for _, g in ipairs(result.air.aa) do gl.DrawGroundCircle(g.x, max(0, Spring.GetGroundHeight(g.x, g.z)), g.z, GM.A.AA_R, 32) end
        gl.LineWidth(1)
    end
    if result.maybe then
        gl.LineWidth(4); gl.Color(0.8, 0.3, 1, 0.95)
        for _, l in pairs(result.maybe.leaks) do gl.BeginEnd(GL.LINE_STRIP, Path, l.way) end
        gl.LineWidth(1)
    end
    if result.front then
        gl.LineWidth(5); gl.Color(1, 0.88, 0.2, 0.95)
        for _, l in pairs(result.front.leaks) do gl.BeginEnd(GL.LINE_STRIP, Path, l.way) end
        gl.LineWidth(1)
    end
    if result.go then
        for _, k in ipairs({ "go", "guard" }) do
            if k == "go" then gl.Color(1, 0.88, 0.2, 0.95) else gl.Color(1, 0.3, 0.25, 0.95) end
            gl.LineWidth(4)
            if result.go[k .. "way"] then gl.BeginEnd(GL.LINE_STRIP, Path, result.go[k .. "way"]) end
            for i, q in ipairs(result.go[k]) do gl.LineWidth(i == 1 and 5 or 2); gl.DrawGroundCircle(q.x, max(0, Spring.GetGroundHeight(q.x, q.z)), q.z, 420, 32) end
        end
        gl.LineWidth(1)
    end
    if mode == "raid" and result.places then
        gl.LineWidth(4); gl.Color(1, 0.85, 0.2, 0.9)
        if result.way then gl.BeginEnd(GL.LINE_STRIP, Path, result.way) end
        for i, q in ipairs(result.places) do
            gl.LineWidth(i == 1 and 5 or 2)
            gl.DrawGroundCircle(q.x, max(0, Spring.GetGroundHeight(q.x, q.z)), q.z, 350, 32)
        end
        gl.LineWidth(1)
    end
    gl.Color(1, 1, 1, 1)
end

local W, ROW, PAD, ROWS = 250, 26, 6, 5
local NAMES = { { "control", "Control" }, { "front", "Front" }, { "go", "Go" }, { "air", "Air" } }
local function Buttons()
    local x, y, h = px, py, ROW
    local w4, w2 = (W - 6) / 4, (W - 2) / 2
    local S, out = sides[side], {}
    for i, n in ipairs(NAMES) do
        local c, r = (i - 1) % 4, floor((i - 1) / 4)
        out[i] = { x + c * (w4 + 2), y - (r + 1) * h - 2 * r, x + c * (w4 + 2) + w4, y - r * h - 2 * r, n[2], mode == n[1], function() mode = n[1] end }
    end
    local function Row(r) return y - (r + 1) * h - 2 * r, y - r * h - 2 * r end
    local a, b = Row(1)
    out[#out + 1] = { x, a, x + W, b, "For: " .. (S and (#S.name > 15 and S.name:sub(1, 14) .. ".." or S.name) or "?") .. (Full() and "   (click: other side)" or "   (the side in view)"), false, function() side = side % max(1, #sides) + 1 end }
    a, b = Row(2)
    out[#out + 1] = { x, a, x + w2, b, "What they know", fog, function() fog = true end }
    out[#out + 1] = { x + w2 + 2, a, x + W, b, Full() and "Everything" or "All in view", not fog, function() fog = false end }
    a, b = Row(3)
    out[#out + 1] = { x, a, x + w2, b, "Trust + scouting", marks, function() marks = not marks end }
    out[#out + 1] = { x + w2 + 2, a, x + W, b, "Map off", mode == "off", function() mode = mode == "off" and "control" or "off" end }
    a, b = Row(4)
    if mode ~= "control" and mode ~= "go" and mode ~= "raid" and mode ~= "value" then return out end
    if mode == "value" then
        local w3 = (W - 4) / 3
        for i, n in ipairs({ { "growth", "Growth" }, { "stands", "Stands there" }, { "wrecks", "+ reclaim" } }) do
            out[#out + 1] = { x + (i - 1) * (w3 + 2), a, x + (i - 1) * (w3 + 2) + w3, b, n[2], worth == n[1], function() worth = n[1] end }
        end
        return out
    end
    out[#out + 1] = { x, a, x + w2, b, mode == "raid" and "Warn of their air" or mode == "go" and "Warn of the air" or "Control: + air", withAir, function() withAir = true end }
    out[#out + 1] = { x + w2 + 2, a, x + W, b, "ground only", not withAir, function() withAir = false end }
    return out
end
local function Maybe()                                        -- the front if a raid is where the side does not see it
    local F, soon = result and result.maybe, nil
    if not F then return "" end
    for _, l in pairs(F.leaks) do if not soon or l.t < soon then soon = l.t end end
    return soon and string.format("Purple: an unseen raid could be in in %.0f s", soon) or "Unseen ones cannot get in either"
end
local function Legend()
    local now = result and result.mode == mode and result.side == side and result
    if mode == "air" then
        local n = now and now.n
        local function To(i, k) local m = now.most and floor(now.most[i] + 0.5); return m and m > n[k] and n[k] .. "-" .. m or tostring(n[k]) end      -- (seen - at most)
        local A = now and now.air
        local free = A and (A.free2 and floor(100 * A.free2 + 0.5) < floor(100 * A.free + 0.5) and string.format("%.0f-%.0f%%", 100 * A.free2, 100 * A.free) or string.format("%.0f%%", 100 * A.free))
        local w, L = n and n[8] > 0, {}
        local function Put(t) if t then L[#L + 1] = t end end
        Put(n and string.format("Fighters %d v %s, air labs %d v %s", n[2], To(2, 4), n[6], To(4, 7)) or "...")
        Put(n and now.t2[1] + now.t2[2] > 0 and string.format("%d v %d of them T2 (counts as 1.8)", now.t2[1], now.t2[2]))
        Put(free and "Lab time free for Shurikens: " .. free)
        Put("Blue: ours: fighters, and no AA we can't stop"); Put("Orange: theirs.  Grey: contested")
        Put("Red: our fighters, but AA we can't stop")
        Put(fog and "Purple line: not sure, they may have more")
        Put(n and string.format("Shurikens %d v %s, their AA %s", n[1], To(1, 3), To(3, 5)))
        Put(n and n[8] + n[9] > 0 and string.format("Wasps %d v %d", n[8], n[9]))
        Put(w and "At their groups: S = Shurikens there / to" or "At their groups: Shurikens there / to"); Put(w and "stop it, W = Wasps in time / to kill it before" or "stop it, in 20 s"); Put(w and "it can be 1,300 from us (seconds)"); Put("(green enough, yellow maybe)"); Put("Ring: their AA, the same: there / to stop it")
        return L
    end
    if mode == "trust" then
        return { now and now.know and string.format("In sight %.0f%% of their army, lost %.0f%%, never", 100 * now.know, 100 * now.lost) or "...", now and now.new and string.format("seen %.0f%% (a guess)", 100 * now.new) or "", "Purple: a hidden raid may be there (chance)", "Ring: where a group was last seen", fog and "" or "Red dots: where the hidden ones really are" }
    end
    if mode == "front" then
        local F, t = result and result.front, "..."
        if F then
            local soon
            for _, l in pairs(F.leaks) do if not soon or l.t < soon then soon = l.t end end
            t = soon and string.format("in in %.0f s (front: +%.0f s)", soon, soon - (F.free or soon)) or F.free and "SHUT, no way in" or "none can come yet"
        end
        return { "Raid of " .. GM.F.NUM .. ": " .. t, "Blue: our front is there first", "Red: the raid is.  Yellow: its ways in", F and string.format("Front %.0fk of %.0fk strength", F.front / 1000, F.own / 1000) or "", Maybe() }
    end
    if mode == "value" and worth == "growth" then
        local g = now and now.growth
        return { "Where each side's growth comes from", "Blue: ours, guard it.  Orange: theirs, stop it", "Number: % of that side's growth", "Hollow: beside working labs: nuke or", "artillery, no tanks (not in the glow)", g and string.format("Last minute: ours +%.0f%%, theirs +%.0f%%%s", 100 * g.rate, 100 * g.rate2, fog and " seen" or "") or "..." }
    end
    if mode == "value" then
        local withWrecks = worth == "wrecks"
        return { "Glow: closer to more that is worth it", withWrecks and "Blue: ours.  Orange: theirs.  Green: wrecks" or "Blue: ours.  Orange: theirs", "Filled: what stands there.  Hollow: room to build", "Number: % of all that side has, next minute too", withWrecks and "Soon: wrecks this fight is likely to leave" or "Wrecks are not counted", now and now.total and string.format("Ours %.0fk, theirs %.0fk%s", now.total[1] / 1000, now.total[2] / 1000, fog and " known" or "") .. (withWrecks and string.format(", wrecks %.1fk", now.wrecks / 1000) or "") or "..." }
    end
    if mode == "control" then return { withAir and "Green: army left, the air counted" or "Green: army left, the ground alone", "Red: enemy has.  Dark: not there in 60 s", "Number: thousand metal left" } end
    if mode == "go" then
        local g = now and now.go
        return { "Where they grow (orange) and we do (red)", "Full: a raid can get in.  Hollow: it can't", "Ground: green only we can raid, red only they", now and now.picked and ("Ours: only the " .. now.picked .. " selected units") or "Select units: only where they can go", "GO: % of their growth, seconds there", "GUARD: % of ours, seconds until they are there", withAir and "air!: the other side's Shurikens can stop it" or "The air is not looked at", g and string.format("Open: %.0f%% of theirs, %.0f%% of ours%s", 100 * g.openB, 100 * g.openA, fog and " (known)" or "") or "..." }
    end
    if mode == "raid" then return { result and result.picked and ("For the " .. result.picked .. " selected units") or "Best of all groups.  Select units: just theirs", "Green: gets there before it is outgunned", "(brighter = longer).  Dark: does not", withAir and "Amber: their Shurikens could stop it there" or "The air is not looked at", "Ring: an edge of their eco it can raid", "(thousand metal it can kill; line = best)" } end
    return {}
end
local function Inside(x, y, r) return x >= r[1] and x <= r[3] and y >= r[2] and y <= r[4] end
local function Title() return { px, py + 2, px + W, py + 24 } end
function widget:DrawScreen()
    if #sides < 2 then return end
    if mode == "control" and result and result.mode == "control" and result.side == side then
        local C = GM.CELL
        for i = 1, G.nx - 1, 3 do for j = 1, G.nz - 1, 3 do
            local v = result.cells[i * G.nz + j + 1]
            local x, z = (i + 0.5) * C, (j + 0.5) * C
            local y = max(0, Spring.GetGroundHeight(x, z))
            if not v.far and Spring.IsSphereInView(x, y, z, 50) then
                local sx, sy = Spring.WorldToScreenCoords(x, y, z)
                gl.Text(string.format("%+.0f", v.left / 1000), sx, sy, 15, "oc")
            end
        end end
    end
    if mode == "front" and result and result.front and result.side == side then
        for _, l in pairs(result.front.leaks) do
            local p = l.way[#l.way]
            local y = max(0, Spring.GetGroundHeight(p.x, p.z))
            if Spring.IsSphereInView(p.x, y, p.z, 50) then
                local sx, sy = Spring.WorldToScreenCoords(p.x, y, p.z)
                gl.Text(string.format("+%.0f s", l.t - result.front.free), sx, sy, 20, "oc")
            end
        end
    end
    if mode == "raid" and result and result.mode == "raid" and result.side == side then
        for i, q in ipairs(result.places or {}) do
            local y = max(0, Spring.GetGroundHeight(q.x, q.z))
            if Spring.IsSphereInView(q.x, y, q.z, 50) then
                local sx, sy = Spring.WorldToScreenCoords(q.x, y, q.z)
                gl.Text((q.air and "\255\255\180\60" or "") .. string.format("%.1fk", q.got / 1000) .. (q.air and " air!" or ""), sx, sy, i == 1 and 22 or 16, "oc")
            end
        end
    end
    local function At(x, z, t, size)
        local y = max(0, Spring.GetGroundHeight(x, z))
        if Spring.IsSphereInView(x, y, z, 50) then local sx, sy = Spring.WorldToScreenCoords(x, y, z); gl.Text(t, sx, sy, size, "oc") end
    end
    if result and result.mode == mode and result.side == side then
        if mode == "air" then
            local function Num(g, x, z, key) At(x, z, string.format("%s%s%.0f / %d%s", g.ok and (g.sure == false and "\255\255\230\70" or "\255\80\255\80") or "\255\255\110\80", key, g.have, g.need, g.need2 and g.need2 > g.need and "-" .. g.need2 or "") .. (g.T and string.format("  %.0f s", g.T) or ""), 20) end
            for _, g in ipairs(result.air.groups) do Num(g, g.x, g.z, g.wasp and "S " or ""); if g.wasp then Num(g.wasp, g.x, g.z + 260, "W ") end end
            for _, g in ipairs(result.air.aa) do Num(g, g.x, g.z, g.wasp and "S " or ""); if g.wasp then Num(g.wasp, g.x, g.z + 260, "W ") end end
        end
        if result.go then
            for _, q in ipairs(result.spots) do At(q.x, q.z, (q.side == "a" and "\255\150\200\255" or "\255\225\190\150") .. string.format("%.0f%% %s", 100 * q.v, q.hard and "by labs" or q.side == "a" and "safe" or "shut"), 14) end
            for i, q in ipairs(result.go.go) do At(q.x, q.z - 200, (q.air and "\255\255\180\60" or "\255\255\235\90") .. string.format("GO %.0f%%  %.0f s%s", 100 * q.v, q.eta, q.air and "  air!" or ""), i == 1 and 22 or 16) end
            for i, q in ipairs(result.go.guard) do At(q.x, q.z - 200, "\255\255\130\120" .. string.format("GUARD %.0f%%  %.0f s", 100 * q.v, q.eta) .. (q.air and ", our air can" or ""), i == 1 and 22 or 16) end
        end
        if mode == "value" then
            local NAME = { { "com", "commander" }, { "lab", "labs" }, { "nano", "nanos" }, { "eco", "eco" }, { "con", "cons" } }
            for _, q in ipairs(result.growth and result.growth.spots or {}) do
                local col = q.side == "a" and "\255\150\200\255" or q.hard and "\255\200\170\140" or "\255\255\190\110"
                At(q.x, q.z, col .. string.format("%.0f%%", 100 * q.v), q.hard and q.side == "b" and 16 or 24)
                At(q.x, q.z + 230, col .. (q.cons > 0 and string.format("%d con%s", q.cons, q.cons == 1 and "" or "s") or "new eco") .. (q.hard and q.side == "b" and ", by labs" or ""), 13)
            end
            for _, q in ipairs(result.value and result.value.spots or {}) do
                if q.side == "r" then
                    At(q.x, q.z - 260, "\255\120\255\120" .. (q.metal >= 100 and string.format("%.1fk", q.metal / 1000) or "") .. (q.soon >= 100 and string.format(" +%.1fk soon", q.soon / 1000) or ""), 18)
                else
                    local t = {}
                    for _, n in ipairs(NAME) do local k = q.n[n[1]]; if k and #t < 3 then t[#t + 1] = n[1] == "com" and n[2] or k .. " " .. (k == 1 and n[2]:gsub("s$", "") or n[2]) end end
                    local col = q.side == "a" and "\255\150\200\255" or "\255\255\190\110"
                    At(q.x, q.z, col .. string.format("%.0f%%", 100 * q.v), 22); At(q.x, q.z + 230, col .. (#t > 0 and table.concat(t, ", ") or "room to build"), 13)
                end
            end
        end
        if marks and mode ~= "trust" and result.peaks then
            local n = 0
            for _, g in ipairs(result.gone) do At(g.x, g.z + 330, "\255\240\160\255" .. string.format("%d lost %.0f s ago", g.n, g.s), 13) end
            for _, q in ipairs(result.peaks) do if not q.home and n < 3 then n = n + 1; At(q.x, q.z, "\255\240\160\255" .. string.format("SCOUT %.0f%%", 100 * q.p), n == 1 and 20 or 15) end end
        end
        if mode == "trust" then
            for _, g in ipairs(result.gone) do At(g.x, g.z + 330, string.format("%d lost %.0f s ago", g.n, g.s), 14) end
            for i, q in ipairs(result.peaks) do At(q.x, q.z, string.format("%.0f%%", 100 * q.p), q.home and 15 or 22) end
            if not fog and Full() then                                        -- the truth beside it: theirs that the side does not see now
                local D = clocks[side].tracks
                for o, S in ipairs(sides) do if o ~= side then for _, t in ipairs(Spring.GetTeamList(S.ally)) do for _, u in ipairs(Spring.GetTeamUnits(t) or {}) do
                    local def = Spring.GetUnitDefID(u)
                    if def and GP.Kind(def).tank and not (D[u] and D[u].seen) and not Spring.GetUnitIsBeingBuilt(u) then local x, _, z = Spring.GetUnitPosition(u); At(x, z, "\255\255\40\40*", 26) end
                end end end end
            end
        end
    end
    local lines = Legend()
    if marks and mode ~= "off" and mode ~= "trust" then lines[#lines + 1] = fog and "Purple: tanks may hide there: don't trust it, scout" or "(no trust marks: everything is known)" end
    local low = py - ROWS * (ROW + 2)
    local bottom = low - 16 * #lines - 8
    gl.Texture(false)
    gl.Color(0, 0, 0, 0.6); gl.Rect(px - PAD, bottom, px + W + PAD, py + 26)
    gl.Color(1, 1, 1, 1); gl.Text("GROUND MAP", px, py + 8, 14, "o")
    local mx, my = Spring.GetMouseState()
    for _, b in ipairs(Buttons()) do
        if b[6] then gl.Color(0.15, 0.55, 0.2, 0.95) elseif Inside(mx, my, b) then gl.Color(0.35, 0.35, 0.45, 0.95) else gl.Color(0.18, 0.18, 0.22, 0.9) end
        gl.Rect(b[1], b[2], b[3], b[4])
        gl.Color(1, 1, 1, 1); gl.Text(b[5], (b[1] + b[3]) / 2, b[2] + 8, 13, "oc")
    end
    for i, l in ipairs(lines) do gl.Text(l, px, low - 2 - 16 * i, 12, "o") end
    gl.Color(1, 1, 1, 1)
end
function widget:IsAbove(x, y) return #sides >= 2 and x >= px and x <= px + W and y >= py - ROWS * (ROW + 2) and y <= py + 24 end
function widget:MousePress(x, y, button)
    if button ~= 1 or not widget:IsAbove(x, y) then return false end
    for _, b in ipairs(Buttons()) do if Inside(x, y, b) then b[7](); Reset(); return true end end
    if Inside(x, y, Title()) then drag = { x - px, y - py } end
    return true
end
local function Keep() px = max(PAD, min(vsx - W - PAD, px)); py = max(ROWS * (ROW + 2) + 100, min(vsy - 30, py)) end
function widget:MouseMove(x, y) if drag then px, py = x - drag[1], y - drag[2]; Keep() end end
function widget:MouseRelease() drag = nil; return false end
function widget:ViewResize(x, y) vsx, vsy = x, y; if py then Keep() end end
function widget:TextCommand(cmd)
    local a = cmd:match("^groundmap%s*(%S*)")
    if not a then return false end
    if a == "control" or a == "raid" or a == "front" or a == "air" or a == "trust" or a == "value" or a == "go" or a == "off" then mode = a
    elseif a == "marks" then marks = not marks
    elseif a == "ground" then withAir = not withAir
    elseif a == "growth" or a == "stands" or a == "reclaim" then worth = a == "reclaim" and "wrecks" or a; mode = "value"
    elseif a == "side" then side = side % max(1, #sides) + 1
    elseif a == "fog" then fog = not fog
    elseif tonumber(a) then GM.F.NUM = max(1, floor(tonumber(a))); mode = "front"
    else for i, n in ipairs(NAMES) do if n[1] == mode then mode = NAMES[i % #NAMES + 1][1]; break end end end
    Reset()
    return true
end

-- ---------------------------------------------------------------- start and stop
local function Name(ally)
    for _, t in ipairs(Spring.GetTeamList(ally)) do
        local _, leader, _, ai = Spring.GetTeamInfo(t, false)
        local n = not ai and leader and leader >= 0 and Spring.GetPlayerInfo(leader, false)
        if n then return n end
    end
    return "side " .. (ally + 1)
end
function widget:Initialize()
    if not Spring.GetSpectatingState() then widgetHandler:RemoveWidget(); return end      -- for watching only, never while playing
    GM, UQ, MC = VFS.Include(DIR .. "ground_math.lua"), VFS.Include(DIR .. "unit_query.lua"), VFS.Include(DIR .. "map_clock.lua")
    GP = VFS.Include(DIR .. "ground_picture.lua").New{ GM = GM, UQ = UQ, STRENGTH = VFS.Include(DIR .. "unit_strength.lua"), VW = VFS.Include(DIR .. "value_weights.lua") }
    GD, NC = VFS.Include(DIR .. "ground_doubt.lua"), VFS.Include(DIR .. "air_count.lua")
    for k, v in pairs(RAID) do GM.R[k] = v end
    G = GM.Grid(Game.mapSizeX, Game.mapSizeZ)
    vsx, vsy = Spring.GetViewGeometry()
    py = py or floor(vsy * 0.55)
    Keep()
    local gaia = Spring.GetTeamAllyTeamID and Spring.GetGaiaTeamID() and select(6, Spring.GetTeamInfo(Spring.GetGaiaTeamID(), false))
    for _, a in ipairs(Spring.GetAllyTeamList()) do
        if a ~= gaia and #Spring.GetTeamList(a) > 0 then
            sides[#sides + 1] = { ally = a, name = Name(a) }
            if a == Spring.GetMyAllyTeamID() then side = #sides end
        end
    end
    local none = { AAUnits = function() return 0 end, IsFig = function() return false end }
    for s, S in ipairs(sides) do
        local seen = setmetatable({ enemies = function()                                   -- what this side has in sight, or on radar after it was seen
            local out = {}
            for _, u in ipairs(Spring.GetAllUnits()) do
                local a = Spring.GetUnitAllyTeam(u)
                if a ~= S.ally and a ~= gaia then
                    local st = Spring.GetUnitLosState(u, S.ally)
                    if st and (st.los or st.radar and st.typed) then out[#out + 1] = u end
                end
            end
            return out
        end }, { __index = UQ })
        doubts[s] = GD.New{ GM = GM, G = G }
        counts[s] = NC.New{ Kind = GP.Kind }
        clocks[s] = MC.New{ UQ = seen, AC = none, Worth = function(def) return GP.Kind(def).w end, teamID = Spring.GetTeamList(S.ally)[1], allyID = S.ally,
            MM = { Clamp = function(x, z, m) return max(m, min(Game.mapSizeX - m, x)), max(m, min(Game.mapSizeZ - m, z)) end } }
    end
end
function widget:Shutdown() if list then gl.DeleteList(list) end end
function widget:GetConfigData() return { px = px, py = py, mode = mode, fog = fog, air = withAir, worth = worth, marks = marks } end
function widget:SetConfigData(d) px, py, mode = d.px or px, d.py or py, d.mode or mode; if d.fog ~= nil then fog = d.fog end; if d.air ~= nil then withAir = d.air end; worth = d.worth or worth; if d.marks ~= nil then marks = d.marks end
    if mode == "raid" or mode == "trust" or mode == "value" then mode = "go" end      -- (no button any more)
end
