-- ground_math.lua -- the two maps of knowledge/learning/studies/2026-12-26_paths_to_value.md (section 10), worked out in game: the bots (ground_maps.lua) and the watching widget (spectator_phi/gui_ground_maps.lua) share this file.  Same rules as the paper versions
-- (data_2026-12-26_clock/hold.py after(), path_picture.py every = True); it orders nothing.
--   CONTROL  if both sides commit to a place, who has army metal left 20 s after our first 300 metal gets there: every unit at its own speed, plus what the nanos beside labs make on average
--   PLACES   what a raid should go for (study 2026-12-26_what_a_place_is_worth.md; user: "the best raid targets are always just the edges of where the enemy eco is"): the outer buildings of what is known,
--            in 500 cells, that are open when the group gets there, by what it can kill there a second spent (the way + the killing + WASTE)
--   RAID     how long a group has at a place before 1.5 x its strength of theirs can be there, if every step of the way is reached in time too; labs near the place count at what they can make when pushed
-- pic = { mv = {{x,z,strength,metal,speed}}, tw = {{x,z,strength,metal,range}}, nano = {{x,z}}, inc = metal/s of their mexes }   (theirs, as far as it is known)
-- tick() is called often: the caller may yield in it to spread the work over frames.
local M = {}
local sqrt, floor, ceil, max, min, huge = math.sqrt, math.floor, math.ceil, math.max, math.min, math.huge
M.CELL = 384
M.C = { H = 80, STEP = 5, AFTER = 20, NEED = 300, REACH = 500, ROAD = 1.15, NANO = 2.7, EDGE = 800, FAR = 60 }                                    -- control
M.R = { BUDGET = false, BOTH_S = 0, THERE_K = false, LABS = 1, KEEP = 1.5, PIN = 0.3, PIN_R = 1200, NANO = 7, FULL = 31, PER_M = 2.55, PUSH = 1300, HORIZON = 120, STAY = 60, FREE = 900, JOIN = 450 }   -- raid
M.W = { EDGE = 0.6, NEAR = 1500, SECT = 24, CELL = 500, R = 700, RATE = 0.05, WASTE = 10, OPEN = 8, MIN = 120, LAB_R = 700 }                                 -- places
M.ASSAULT = { corraid = 1, correap = 1, corgator = 1, armflash = 1, armstump = 1, armlatnk = 1, armfast = 1, armbull = 1 }                        -- who may go in among their labs (paths.py)

function M.Grid(sx, sz)
    local G = { nx = ceil(sx / M.CELL), nz = ceil(sz / M.CELL) }
    G.n = G.nx * G.nz
    return G
end
local function Centre(G, c) local i = floor((c - 1) / G.nz); return (i + 0.5) * M.CELL, (c - 1 - i * G.nz + 0.5) * M.CELL end
M.Centre = Centre

-- AIR (#340, user 2026-12-26: "the ground army does not know anything about the air army"): what the air is worth at a place, in metal of tanks taken out of the fight there.   air = { sh = {{x,z,speed}} (stunners), fig = {{x,z,speed}}, aa = {{x,z,T1 AA units}} }
--   the stunners that can be there in T s, fewer when more of their fighters can be; less PER_AA for each AA unit within AA_R of the place; WORTH each.  1,763 recorded fights: who loses less 0.69 without the air, 0.82 with it (0.5 = a coin);
--   ground even: we have more left in 62% when our air is worth 1k more there, 20% when theirs is.  Not in it: bombers and gunships (hardly any before 12:00).
--   ALONE: stunners that stop a group by themselves (arena 2026-12-22: 0.9 a tank, 2 a truck, x 1.25); fewer die for nothing
M.A = { T = 20, REACH = 300, PER_AA = 2.5, AA_R = 900, WORTH = 200, TANK = 0.9, TRUCK = 2, MARGIN = 1.25 }
--   FIG_R: a fighter counts from as far off as a Gator drives in T s, 1,700 (+ REACH): 5.7 s of a T1 fighter, 4.5 s of a T2 one (user 2026-12-27: "air fights happen much faster").  Who loses less of a fighter fight: told 0.80-0.90 by this, 0.61-0.67 by 20 s of flight.
--   WASP: { HP = health one kills in T s, the flight in and the turns counted, AA, POW = the arena's 1.25 x 2.6 x (AA in Furies) ^ 1.4 on top }: right in 33 of 36 arena raids (studies/2026-12-25_wasps_v_aa.md)
M.FIG_R = 1700
M.WASP = { HP = 1670, AA = 3.25, POW = 1.4, METAL = 370 }
M.FURY = { corsent = 1, armyork = 1, coraak = 0.65, armaak = 0.55, corflak = 1.4, armflak = 1.4, corerad = 1.6, cormadsam = 0.5, corrl = 0.1, armrl = 0.1, corban = 0.25, corsumo = 0.15, corkarg = 0.5, cordemon = 0.5, armraz = 0.15, armcroc = 0.1, armcir = 1.6, armferret = 0.5, armamph = 0.1, armlatnk = 0.1 }      -- AA in Furies (the rest: 0.15 a T1 unit, 1 a T2 one)
M.AAW = { corerad = 5, armcir = 5, cormadsam = 2, armferret = 2, armamph = 1, armlatnk = 1, corkarg = 3, cordemon = 3, armcroc = 0.25 }      -- AA in T1 AA units where the tech level says it wrong (the rest: 1 a T1 one, 5 a T2 one)
M.AA_ALSO = { corban = 1, corsumo = 1.5, armraz = 1.5 }                                                      -- (shoots both; the rest: whoever has a gun for aircraft only).  Mammoth, Can (user 2026-12-27: "passable AA v T1"; arena: 10 over three of them, left:
--   T1 fighters 8.0 Mammoth, 10 Can, 7.2 Lasher;  Shurikens 2.0, 9.5, 5.8;  T2 fighters 10 all).  A Can reaches 275 only: nothing to who flies past, but Shurikens that stun it stand in it.
--   The rest (knowledge/learning/studies/2026-12-27_tanks_that_shoot_air.md): Razorback as a Mammoth; Karganeth, Demon ~3 Lashers, T2 fighters too; Jaguar, Platypus, Banisher ~1; Turtle hardly any
-- Shurikens that stun one tank, its own AA counted: these (arena), others 0.9, big ones (over BIG.HP) health / BIG.PER, a guess from the Can and the Mammoth
M.STUN = { corcan = 4, corsumo = 10, armcroc = 8, armraz = 10.5, corkarg = 11, cordemon = 14, corban = 4 }
M.BIG = { HP = 2500, PER = 1550 }
-- Wasps that kill a group before it is within HOME of our eco (user 2026-12-27: seen 3k out and not to come within 1.3k = 1.7k of its travel to kill it in): all dead after their flight + A + health / (DPS x Wasps); arena, 56 cells: right in 52
--   the seconds it has: at least MIN (it is there already), at most MAX
M.RUN = { HOME = 1300, A = 6.4, DPS = 132, IN = 500, V = 159, MIN = 20, MAX = 60 }
local function There(list, x, z) local n, P = 0, M.A; for q = 1, #list do local u = list[q]; if (u[1] - x) ^ 2 + (u[2] - z) ^ 2 <= (u[3] * P.T + P.REACH) ^ 2 then n = n + (u[4] or 1) end end return n end
local function Figs(list, x, z) local n, r = 0, (M.FIG_R + M.A.REACH) ^ 2; for q = 1, #list do local u = list[q]; if (u[1] - x) ^ 2 + (u[2] - z) ^ 2 <= r then n = n + (u[4] or 1) end end return n end      -- in T1 fighters
local function AAOver(list, x, z, k) local n, P = 0, M.A; for q = 1, #list do local u = list[q]; if (u[1] - x) ^ 2 + (u[2] - z) ^ 2 <= P.AA_R ^ 2 then n = n + (u[k or 3] or 0) end end return n end
-- their AA at a place: T1 units, Furies, health, and how many of the units are T2 ones
local function AAat(list, x, z)
    local n, f, h, t = 0, 0, 0, 0
    for q = 1, #list do local u = list[q]; if (u[1] - x) ^ 2 + (u[2] - z) ^ 2 <= M.A.AA_R ^ 2 then n, f, h, t = n + u[3], f + (u[4] or 0), h + (u[5] or 0), t + (u[6] and u[3] or 0) end end
    return n, f, h, t
end
local function WaspNeed(hp, fury) return hp / M.WASP.HP + M.WASP.AA * fury ^ M.WASP.POW end
local function Sky(sh, f, g) return g > f and sh * (f + 1) / (g + 1) or sh end               -- (what gets through when they have more fighters)
function M.AirAt(mine, theirs, x, z)
    local P = M.A
    local r = { sh = There(mine.sh, x, z), fig = Figs(mine.fig, x, z), sh2 = There(theirs.sh, x, z), fig2 = Figs(theirs.fig, x, z), aa = AAOver(theirs.aa, x, z), aa2 = AAOver(mine.aa, x, z) }
    r.go, r.go2 = Sky(r.sh, r.fig, r.fig2), Sky(r.sh2, r.fig2, r.fig)      -- (the fighters already near: the fight is on.  M.Air asks for aircraft still on their way, and takes the fighters that can come along)
    r.a, r.b = P.WORTH * max(0, r.go - P.PER_AA * r.aa), P.WORTH * max(0, r.go2 - P.PER_AA * r.aa2)
    return r
end
-- WHO HAS THE AIR (#348, user 2026-12-27: "air control is about figs and lab time ... the atg is just what you do with a won air"): fighters within FIG_R + what the air labs could add in T s, less the flight from the lab (the time banked before a fight, not during it).
--   36 games: air-to-ground out near the enemy dies within 45 s: told 0.76 by this, 0.73 by the fighters alone (0.5 = a coin); dies within 15 s: 45% where they have 2x our fighters, 25% even, 10% where we have 2x theirs.
--   free = the share of our air lab time that can go to air-to-ground for a minute and still match them if all of theirs goes to fighters.  Kept to: ahead a minute later 75%, .3+ over it: 35% (mostly the side that was ahead already)
--   T2 = what one T2 fighter counts for (#349): 20 T1 v 12 T2 is even in the arena (14 in tight boxes), 1.6-2.6 fit the recorded fights alike
M.SKY = { LAB = 4.1 / 60, V = 300, EVEN = 0.4, T2 = 1.8 }                                                 -- LAB: fighters a second from one air lab working (median)
-- fighters now (within FIG_R) and soon (within T s of flight), the labs in both
function M.FigsAt(a, x, z)
    local n, w, P = 0, 0, M.A
    for _, u in ipairs(a.fig) do
        local d, q = (u[1] - x) ^ 2 + (u[2] - z) ^ 2, u[4] or 1
        if d <= (M.FIG_R + P.REACH) ^ 2 then n = n + q end
        if d <= (u[3] * P.T + P.REACH) ^ 2 then w = w + q end
    end
    local lab = 0
    for _, l in ipairs(a.labs or {}) do lab = lab + M.SKY.LAB * (l[3] or 1) * max(0, P.T - sqrt((l[1] - x) ^ 2 + (l[2] - z) ^ 2) / M.SKY.V) end
    return n + lab, w + lab
end
-- -1..1: the mean of now and soon.  Ours now and theirs soon = even: a quick pass, not ours (user 2026-12-27, 7:54: "neither side has complete control so it is contested").
--   air-to-ground near the enemy, dead within 15 s: ours in both 10%, ours now but theirs soon 44%, theirs now but ours soon 22%, theirs in both 64%.  By this mean: ours 13%, even 36%, theirs 66%
local function Tone(f, g) return max(-1, min(1, math.log((f + 1) / (g + 1)) / 1.2)) end
local function Tones(mine, theirs, x, z) local f, fw = M.FigsAt(mine, x, z); local g, gw = M.FigsAt(theirs, x, z); return (Tone(f, g) + Tone(fw, gw)) / 2, fw, gw end
local function Sum(l, k) local n = 0; for _, u in ipairs(l) do n = n + (u[k] or 1) end return n end
function M.FreeLab(mine, theirs)
    local ours = 60 * M.SKY.LAB * Sum(mine.labs, 3)
    return ours > 0 and max(0, min(1, 1 - (Sum(theirs.fig, 4) + 60 * M.SKY.LAB * Sum(theirs.labs, 3) - Sum(mine.fig, 4)) / ours)) or 0
end
-- GROUND AA (#351, user 2026-12-27: "air control is can you kill everything that would kill your air: first enough of the enemy figs, then enough atg to kill / stun any enemy AA"):
--   can = how many times over the Shurikens and Wasps that can be there in T s stop the AA within AA_R (2.5 Shurikens a T1 AA unit, WaspNeed; the two shares added).  AA the other side cannot stop counts as fighters, 1 a T1 unit
--   (402 fighter fights: who loses less 0.86 -> 0.91), T2 AA half as much against T2 fighters (arena only: 10 over one Fury, 2 T1 or 8 T2 come out).  AA we cannot stop: never ours; shut = our fighters alone would hold it.
--   36 games, air-to-ground near the enemy dead within 15 s: ours 13%, contested 41%, theirs 71%, shut 83%
local function T2Share(a) local n, t = 0, 0; for _, u in ipairs(a.fig) do local w = u[4] or 1; n = n + w; if w > 1 then t = t + w end end return n > 0 and t / n or 0 end
local function Can(a, x, z, units, fury, hp, f, g)
    if units <= 0 then return huge end
    return Sky(There(a.sh, x, z), f, g) / (M.A.PER_AA * units) + Sky(There(a.wasp or {}, x, z), f, g) / max(0.1, WaspNeed(hp, fury))
end
-- the air map: { cells = { [cell] = { f, g (fighters ours, theirs, that can be there in T s), tone -1..1 (0 = even), side, shut } }, aa = { x, z, have, need, ok, need2, sure, wasp = { have, need, need2 } } (their AA: can we stop it?), free, free2 (with more), groups = { x, z, n (tanks), have, need, ok } of theirs: can our Shurikens stop it alone?  wasp = { have, need, ok } (only when we have some): can our Wasps kill it before it is within 1,300 of our eco, T s? }
-- more (air_count.lua) = the most they may have: cells[c].unsure = that would change its colour; groups[i].need2, sure = enough even then
local function Side(t) return t > M.SKY.EVEN / 1.2 and 1 or t < -M.SKY.EVEN / 1.2 and -1 or 0 end
local function Look(mine, theirs, x, z, ts, ts2)
    local f, fw = M.FigsAt(mine, x, z); local g, gw = M.FigsAt(theirs, x, z)
    local a, af, ah, at = AAat(theirs.aa, x, z); local b, bf, bh, bt = AAat(mine.aa, x, z)
    local can, can2 = Can(mine, x, z, a, af, ah, fw, gw), Can(theirs, x, z, b, bf, bh, gw, fw)
    local w, v = can >= 1 and 0 or a - 0.5 * at * ts, can2 >= 1 and 0 or b - 0.5 * bt * ts2
    local tone = (Tone(f + v, g + w) + Tone(fw + v, gw + w)) / 2
    local side, shut = Side(tone), can < 1 and Side((Tone(f, g) + Tone(fw, gw)) / 2) == 1
    if can < 1 then side = min(side, 0) end
    return { tone = tone, f = fw, g = gw, side = side, shut = shut, aa = a, aa2 = b }
end
-- Wasps ours that can still get to a group at x, z (speed v) in T s, and how many it takes: hp, fury = the AA with it
local function WaspRun(list, x, z, v, T, hp, fury)
    local R, n, fly = M.RUN, 0, 0
    for _, u in ipairs(list) do
        local t = max(0, sqrt((u[1] - x) ^ 2 + (u[2] - z) ^ 2) - R.IN) / (R.V + v)
        if t + R.A < T then n = n + (u[4] or 1); fly = fly + t * (u[4] or 1) end
    end
    return n, ceil(hp / R.DPS / max(1, T - R.A - (n > 0 and fly / n or 0)) + M.WASP.AA * fury ^ M.WASP.POW)
end
-- eco = {{x, z}} ours (nil: MIN s for every group)
function M.Air(G, mine, theirs, mv, tick, more, eco)
    local P, out = M.A, { cells = {}, groups = {}, aa = {} }
    local s1, s2, s3 = T2Share(mine), T2Share(theirs), more and T2Share(more)
    out.free, out.free2 = M.FreeLab(mine, theirs), more and M.FreeLab(mine, more)
    for c = 1, G.n do
        local x, z = Centre(G, c)
        local r = Look(mine, theirs, x, z, s1, s2)
        if more then local m = Look(mine, more, x, z, s1, s3); r.unsure = r.side ~= m.side or r.shut ~= m.shut end
        out.cells[c] = r
        tick()
    end
    local function Need(hp, fury) return ceil(WaspNeed(hp, fury)) end
    for _, g in ipairs(M.Groups(mv, 700)) do if #g >= 2 then
        local x, z, hp, stun, v = 0, 0, 0, 0, 0
        for _, u in ipairs(g) do hp = hp + (u[7] or 0); stun = stun + (u[8] or P.TANK); v = v + u[5] / #g end
        for _, u in ipairs(g) do x, z = x + u[1] / #g, z + u[2] / #g end
        local r, tone, fw, gw = M.AirAt(mine, theirs, x, z), Tones(mine, theirs, x, z)
        local e = { x = x, z = z, n = #g, have = Sky(r.sh, fw, gw), need = ceil(P.MARGIN * (stun + P.TRUCK * r.aa)) }
        local open = Side(tone) >= 0                                                 -- (enough only where their fighters do not have the air: there it would all die)
        e.ok = e.have >= e.need and open; out.groups[#out.groups + 1] = e
        local T, near = M.RUN.MIN, nil                                                 -- (s until it can be at our 1,300)
        for _, b in ipairs(eco or {}) do local d = (b[1] - x) ^ 2 + (b[2] - z) ^ 2; if not near or d < near then near = d end end
        if near then T = max(T, min(M.RUN.MAX, (sqrt(near) - M.RUN.HOME) / v)) end
        local w, wn
        if mine.wasp and #mine.wasp > 0 then w, wn = WaspRun(mine.wasp, x, z, v, T, hp, AAOver(theirs.aa, x, z, 4)) end
        if w then e.wasp = { have = Sky(w, fw, gw), need = wn, T = T }; e.wasp.ok = e.wasp.have >= e.wasp.need and open end
        if more then
            local q, t2, f2, g2 = M.AirAt(mine, more, x, z), Tones(mine, more, x, z)
            local still, go = Side(t2) >= 0, Sky(q.sh, f2, g2)
            e.need2 = ceil(P.MARGIN * (stun + P.TRUCK * q.aa)); e.sure = e.ok and go >= e.need2 and still
            if w then local _, n2 = WaspRun(mine.wasp, x, z, v, T, hp, AAOver(more.aa, x, z, 4)); e.wasp.need2 = n2; e.wasp.sure = e.wasp.ok and Sky(w, f2, g2) >= e.wasp.need2 and still end
        end
        tick()
    end end
    -- their AA, the thickest places first: what is not at one of the groups above (there the AA is in the numbers)
    local left = {}
    for _, u in ipairs(theirs.aa) do left[#left + 1] = u end
    while #left > 0 and #out.aa < 15 do
        local best, bn
        for _, u in ipairs(left) do local n = AAat(left, u[1], u[2]); if not bn or n > bn then best, bn = u, n end end
        if bn < 2 then break end
        local x, z, w, rest = 0, 0, 0, {}
        for _, u in ipairs(left) do if (u[1] - best[1]) ^ 2 + (u[2] - best[2]) ^ 2 <= P.AA_R ^ 2 then x, z, w = x + u[1] * u[3], z + u[2] * u[3], w + u[3] else rest[#rest + 1] = u end end
        x, z, left = x / w, z / w, rest
        local at = false
        for _, g in ipairs(out.groups) do if (g.x - x) ^ 2 + (g.z - z) ^ 2 <= P.AA_R ^ 2 then at = true end end
        if not at then
            local function Ask(t)
                local n, f, h = AAat(t.aa, x, z)
                local tone, fw, gw = Tones(mine, t, x, z)
                return Can(mine, x, z, n, f, h, fw, gw) >= 1 and Side(tone) >= 0, ceil(P.PER_AA * n), Need(h, f), Sky(There(mine.sh, x, z), fw, gw), Sky(There(mine.wasp or {}, x, z), fw, gw)
            end
            local ok, ns, nw, s, w1 = Ask(theirs)
            local e = { x = x, z = z, have = s, need = ns, ok = ok }
            if mine.wasp and #mine.wasp > 0 then e.wasp = { have = w1, need = nw, ok = ok } end
            if more then local k, n2, w2 = Ask(more); e.need2, e.sure = n2, ok and k; if e.wasp then e.wasp.need2, e.wasp.sure = w2, e.sure end end
            out.aa[#out.aa + 1] = e
        end
        tick()
    end
    return out
end

-- own = {{x,z,strength,metal,speed,assault}}, nanos = {{x,z}} ours -> { [cell] = { left = metal, tone = -1..1, far = bool } }     (mine, theirs = the air of both sides, nil = the ground alone, as the bots ask it)
function M.Control(G, pic, own, nanos, tick, mine, theirs)
    local P, out = M.C, {}
    local last = P.H / P.STEP
    local function Add(units, B, x, z, skip)
        for q = 1, #units do
            local u = units[q]
            if not (skip and not u[6]) then
                local k = ceil(max(0, sqrt((u[1] - x) ^ 2 + (u[2] - z) ^ 2) - P.REACH) * P.ROAD / u[5] / P.STEP)
                if k <= last then B[k] = B[k] + u[4] end
            end
        end
    end
    local function Send(ns, N, D, x, z)
        for q = 1, #ns do
            local d = max(0, sqrt((ns[q][1] - x) ^ 2 + (ns[q][2] - z) ^ 2) - P.REACH) * P.ROAD / 72
            local k = ceil(d / P.STEP)
            if k <= last then N[k], D[k] = N[k] + 1, D[k] + d end
        end
    end
    local A, E, An, Ad, En, Ed = {}, {}, {}, {}, {}, {}
    for c = 1, G.n do
        local x, z = Centre(G, c)
        for k = 0, last do A[k], E[k], An[k], Ad[k], En[k], Ed[k] = 0, 0, 0, 0, 0, 0 end
        local near = false
        for q = 1, #pic.nano do if (pic.nano[q][1] - x) ^ 2 + (pic.nano[q][2] - z) ^ 2 < P.EDGE ^ 2 then near = true; break end end
        Add(own, A, x, z, near); Add(pic.mv, E, x, z); Send(nanos, An, Ad, x, z); Send(pic.nano, En, Ed, x, z)
        local fix = 0
        for q = 1, #pic.tw do local t = pic.tw[q]; if (t[1] - x) ^ 2 + (t[2] - z) ^ 2 <= (t[5] + 200) ^ 2 then fix = fix + t[4] end end
        local a, e, an, ad, en, ed, first, stop, oa, oe = 0, fix, 0, 0, 0, 0, nil, last, 0, 0
        for k = 0, last do
            a, e, an, ad, en, ed = a + A[k], e + E[k], an + An[k], ad + Ad[k], en + En[k], ed + Ed[k]
            oa, oe = a + P.NANO * (an * k * P.STEP - ad), e + P.NANO * (en * k * P.STEP - ed)
            if not first and oa >= P.NEED then first = k; stop = min(last, k + P.AFTER / P.STEP) end
            if first and k == stop then break end
        end
        if mine and theirs then local r = M.AirAt(mine, theirs, x, z); oa, oe = oa - min(oa, r.b), oe - min(max(0, oe - fix), r.a) end
        local far = not first or first * P.STEP > P.FAR
        out[c] = { left = far and 0 or oa - oe, tone = far and 0 or max(-1, min(1, math.log((oa + 300) / (max(0, oe) + 300)) / 1.1)), far = far, ours = oa, theirs = oe }
        tick()
    end
    return out
end

-- our units linked within JOIN of each other -> lists
function M.Groups(units, join)
    local J, cell, done, out = join or M.R.JOIN, {}, {}, {}
    for _, u in ipairs(units) do local k = floor(u[1] / J) * 1000 + floor(u[2] / J); cell[k] = cell[k] or {}; table.insert(cell[k], u) end
    for _, s in ipairs(units) do if not done[s] then
        local st, g = { s }, {}
        done[s] = true
        while #st > 0 do
            local u = table.remove(st); g[#g + 1] = u
            local cx, cz = floor(u[1] / J), floor(u[2] / J)
            for a = -1, 1 do for b = -1, 1 do for _, w in ipairs(cell[(cx + a) * 1000 + cz + b] or {}) do
                if not done[w] and (w[1] - u[1]) ^ 2 + (w[2] - u[2]) ^ 2 <= J * J then done[w] = true; st[#st + 1] = w end
            end end end
        end
        out[#out + 1] = g
    end end
    return out
end
local function Median(g, k)
    local t = {}
    for i, u in ipairs(g) do t[i] = u[k] end
    table.sort(t)
    local n = #t
    return n % 2 == 1 and t[(n + 1) / 2] or (t[n / 2] + t[n / 2 + 1]) / 2
end

local NB = {}
for a = -2, 2 do for b = -2, 2 do
    local p, q = math.abs(a), math.abs(b)
    if (p == 1 or q == 1) and not (p == 0 and q == 0) then NB[#NB + 1] = { a, b, sqrt(a * a + b * b), p == 2 or q == 2 } end
end end
local function Reach(G, shut, x, z, speed, tick, from, goal, stay)      -- (from: several starts {{x,z}}; goal: cells where the way ends; stay: open round a start, instead of FREE)
    local C, nx, nz, H = M.CELL, G.nx, G.nz, M.R.HORIZON
    local arr, free, prev = {}, {}, {}
    for c = 1, G.n do local cx, cz = Centre(G, c); arr[c] = huge; free[c] = not from and (cx - x) ^ 2 + (cz - z) ^ 2 <= M.R.FREE ^ 2 end
    local ht, hc, n = {}, {}, 0
    local function Push(t, c)
        n = n + 1
        local i = n
        while i > 1 do local p = floor(i / 2); if ht[p] <= t then break end ht[i], hc[i] = ht[p], hc[p]; i = p end
        ht[i], hc[i] = t, c
    end
    for _, o in ipairs(from or { { x, z } }) do
        local s = max(0, min(nx - 1, floor(o[1] / C))) * nz + max(0, min(nz - 1, floor(o[2] / C))) + 1
        if arr[s] > 0 then arr[s] = 0; Push(0, s) end
        if from then for c = 1, G.n do local cx, cz = Centre(G, c); if (cx - o[1]) ^ 2 + (cz - o[2]) ^ 2 <= stay ^ 2 then free[c] = true end end end
    end
    while n > 0 do
        local t, c = ht[1], hc[1]
        local lt, lc = ht[n], hc[n]
        n = n - 1
        if n > 0 then
            local i = 1
            while true do
                local k = 2 * i
                if k > n then break end
                if k < n and ht[k + 1] < ht[k] then k = k + 1 end
                if ht[k] >= lt then break end
                ht[i], hc[i] = ht[k], hc[k]; i = k
            end
            ht[i], hc[i] = lt, lc
        end
        if t <= arr[c] and t <= H and not (goal and goal[c]) then
            local i = floor((c - 1) / nz); local j = c - 1 - i * nz
            for q = 1, #NB do
                local b = NB[q]
                local p, r = i + b[1], j + b[2]
                if p >= 0 and p < nx and r >= 0 and r < nz then
                    local u, d = t + b[3] * C / speed, p * nz + r + 1
                    if u < arr[d] and (free[d] or u < shut[d]) then
                        local ok = not b[4]
                        if not ok then                                                       -- a long step: the cell between has to be open as well
                            local hi, hj = b[1] / 2, b[2] / 2
                            local fi, fj = b[1] % 2 == 0 and hi or b[1], b[2] % 2 == 0 and hj or b[2]
                            local si, sj = b[1] % 2 == 0 and hi or 0, b[2] % 2 == 0 and hj or 0
                            local ca, cb = (i + fi) * nz + j + fj + 1, (i + si) * nz + j + sj + 1
                            if from then ok = (free[ca] or u < shut[ca]) and (free[cb] or u < shut[cb])      -- (no squeezing between two cells that are shut)
                            else ok = free[ca] or u < shut[cb] end
                        end
                        if ok then arr[d] = u; prev[d] = c; Push(u, d) end
                    end
                end
            end
            tick()
        end
    end
    return arr, prev
end

-- groups = list of { units = {{x,z,strength,metal,speed}}, rest = {{x,z,strength}} } -> { [cell] = seconds open there, the best of the groups }, and each group's own { arr, shut, prev, x, z, v }
function M.Raid(G, pic, groups, tick)
    local P, out = M.R, {}
    local S, last = 2, M.R.HORIZON / 2
    local mv, nano, ng = pic.mv, pic.nano, #groups
    local full = #nano > 0 and max(P.NANO, min(P.FULL, P.PER_M * pic.inc / #nano)) or P.NANO
    local g, crowd = {}, {}
    for e = 1, #mv do local s = 0; for o = 1, #mv do if (mv[o][1] - mv[e][1]) ^ 2 + (mv[o][2] - mv[e][2]) ^ 2 <= P.PIN_R ^ 2 then s = s + mv[o][3] end end crowd[e] = s; tick() end
    for q = 1, ng do
        local w, W, all = 0, {}, 0
        for _, u in ipairs(groups[q].units) do w = w + u[3] end
        for e = 1, #mv do                                                                    -- one of theirs that the rest of our army holds counts for less
            local s = 0
            for _, u in ipairs(groups[q].rest) do if (u[1] - mv[e][1]) ^ 2 + (u[2] - mv[e][2]) ^ 2 <= P.PIN_R ^ 2 then s = s + u[3] end end
            W[e] = P.BUDGET and mv[e][3] or mv[e][3] * (1 - (1 - P.PIN) * min(1, s / max(1, crowd[e]))); all = all + W[e]
        end
        g[q] = { lim = P.KEEP * w, there = P.THERE_K and P.THERE_K * w or huge, W = W, all = all, x = Median(groups[q].units, 1), z = Median(groups[q].units, 2), v = Median(groups[q].units, 5), shut = {} }
        tick()
    end
    -- LABS (1 = all of it goes after the group; the user's mirror game 2026-12-26 7:54-8:40: 26 nanos closed the raid that won it, while what they made stood in the middle): the share of what their labs make
    -- that comes when the rest of our army is at least as strong as all of theirs we know of; less of a rest holds down less of it
    -- BUDGET (false = off; user 2026-12-26: "giving each side a budget: they can send things to stop a raid but that pulls from their budget, so that makes the middle a little bit better"): what can come after the group
    -- is at most what they have and make by then LESS what they need to hold the rest of our army (its strength / BUDGET).  Instead of PIN and LABS: nothing counts twice, here and in the middle
    -- BOTH_S (game 8 2026-12-26: 7 of its 8 raid parties died beside the army that was "holding the middle"; the user's went wide): one of theirs that is there within so many seconds does both, it hits the group and is back;
    -- only from further off does coming cost them the middle
    -- THERE_K (false = off): KEEP is for enemies that come one after the other; those there within BOTH_S stand together, so the place (and the way through it) is shut once they are this many times the group (14 Incisors, 4,400,
    -- went beside 5,500 known: under KEEP that is open)
    local their, held, need = 0, {}, {}
    for e = 1, #mv do their = their + mv[e][3] end
    for q = 1, ng do
        local s = 0
        for _, u in ipairs(groups[q].rest) do s = s + u[3] end
        held[q] = P.BUDGET and 1 or 1 - (1 - P.LABS) * min(1, s / max(1, their))
        need[q] = P.BUDGET and s / P.BUDGET or 0
    end
    local T, N, D, made, sum = {}, {}, {}, {}, {}
    for c = 1, G.n do
        local x, z = Centre(G, c)
        out[c] = 0
        for e = 1, #mv do T[e] = ceil(max(0, sqrt((mv[e][1] - x) ^ 2 + (mv[e][2] - z) ^ 2) - 500) * 1.15 / mv[e][5] / S) end
        for k = 0, last do N[k], D[k] = 0, 0 end
        local rate = P.NANO
        for q = 1, #nano do
            local d = sqrt((nano[q][1] - x) ^ 2 + (nano[q][2] - z) ^ 2)
            if d <= P.PUSH then rate = full end
            d = max(0, d - 500) * 1.15 / 75
            local k = ceil(d / S)
            if k <= last then N[k], D[k] = N[k] + 1, D[k] + d end
        end
        local n, d = 0, 0
        for k = 0, last do n, d = n + N[k], d + D[k]; made[k] = rate * (n * k * S - d) end
        local fix, stand = 0, 0
        if P.THERE_K then for e = 1, #mv do if T[e] * S <= P.BOTH_S then stand = stand + mv[e][3] end end end
        for q = 1, #pic.tw do local t = pic.tw[q]; if (t[1] - x) ^ 2 + (t[2] - z) ^ 2 <= (t[5] + 200) ^ 2 then fix = fix + t[3] end end
        for q = 1, ng do
            local h = g[q]
            local shut = P.HORIZON
            if fix > h.lim or fix + stand > h.there then shut = 0
            elseif fix + h.all + made[last] * held[q] > h.lim then
                for k = 0, last do sum[k] = 0 end
                local W = h.W
                for e = 1, #mv do local k = T[e]; if k <= last then sum[k] = sum[k] + W[e] end end
                local s, both = fix, 0
                for k = 0, last do
                    s = s + sum[k]
                    if k * S <= P.BOTH_S then both = both + sum[k] end
                    local come = s + made[k] * held[q]
                    if P.BUDGET then come = min(come, fix + max(both, their + full * #nano * k * S - need[q])) end
                    if come > h.lim then shut = max(0, k * S - 1); break end
                end
            end
            h.shut[c] = shut
        end
        tick()
    end
    for q = 1, ng do
        local arr, prev = Reach(G, g[q].shut, g[q].x, g[q].z, g[q].v, tick)
        g[q].arr, g[q].prev = arr, prev
        for c = 1, G.n do if arr[c] < huge then out[c] = max(out[c], min(P.STAY, g[q].shut[c] - arr[c])) end end
    end
    return out, g
end

local function CellOf(G, x, z) return max(0, min(G.nx - 1, floor(x / M.CELL))) * G.nz + max(0, min(G.nz - 1, floor(z / M.CELL))) + 1 end
M.CellOf = CellOf

-- b = {{x, z, worth, lab}} (their known buildings): b[i].edge = the share of them that lie less open than it (1 = the outermost).  Open = the widest side round it, of SECT, with none of their others within NEAR
function M.Edges(b, tick)
    local P, sorted = M.W, {}
    for i = 1, #b do
        local bin, any, x, z = {}, false, b[i][1], b[i][2]
        for j = 1, #b do
            local dx, dz = b[j][1] - x, b[j][2] - z
            local d = dx * dx + dz * dz
            if d > 3600 and d <= P.NEAR * P.NEAR then bin[floor((math.atan2(dz, dx) / 6.2831853 + 1) * P.SECT) % P.SECT] = true; any = true end
        end
        local run, best = 0, 0
        for s = 0, 2 * P.SECT - 1 do if bin[s % P.SECT] then run = 0 else run = run + 1; best = max(best, run) end end
        b[i].gap = any and best or P.SECT
        sorted[i] = b[i].gap
        tick()
    end
    table.sort(sorted)
    local lo, hi = {}, {}
    for i = 1, #sorted do lo[sorted[i]] = lo[sorted[i]] or i - 1; hi[sorted[i]] = i end
    for i = 1, #b do b[i].edge = (lo[b[i].gap] + hi[b[i].gap]) / 2 / #b end
end
-- r = one group of Raid's second answer, m = its metal, b = after Edges, cons = {{x, z, worth}} seen now -> places, the best first: { x, z, n, v (worth there), got (what it can kill), eta, open (s), s, cell, key }
function M.Places(G, r, m, b, cons, tick, any)                                                   -- any: the inside of their base counts too
    local P, cells, out = M.W, {}, {}
    local k = max(1, P.RATE * m)
    for i = 1, #b do
        local q = b[i]
        if (any or q.edge >= P.EDGE) and not q[4] then
            local key = floor(q[1] / P.CELL) * 1000 + floor(q[2] / P.CELL)
            local c = cells[key]
            if not c then c = { x = 0, z = 0, n = 0, v = 0, key = key }; cells[key] = c; out[#out + 1] = c end
            c.x, c.z, c.n = c.x + q[1], c.z + q[2], c.n + 1
        end
    end
    for i = #out, 1, -1 do
        local c = out[i]
        c.x, c.z = c.x / c.n, c.z / c.n
        for j = 1, #b do local q = b[j]; if (any or q.edge >= P.EDGE) and not q[4] and (q[1] - c.x) ^ 2 + (q[2] - c.z) ^ 2 <= P.R * P.R then c.v = c.v + q[3] end end
        for j = 1, #cons do if (cons[j][1] - c.x) ^ 2 + (cons[j][2] - c.z) ^ 2 <= P.R * P.R then c.v = c.v + cons[j][3] end end
        c.cell = CellOf(G, c.x, c.z)
        c.eta = r.arr[c.cell]
        c.open = c.eta < huge and r.shut[c.cell] - c.eta or 0
        c.got = min(c.v, k * min(M.R.STAY, max(0, c.open)))
        if c.open < P.OPEN or c.got < P.MIN then table.remove(out, i)
        else c.s = c.got / (c.eta + min(M.R.STAY, c.v / k) + P.WASTE) end
        tick()
    end
    table.sort(out, function(p, q) if p.s ~= q.s then return p.s > q.s end return p.key < q.key end)
    return out
end
-- the timed way of a group to a cell: points from the group on
function M.Way(G, r, c)
    local o = {}
    while c and #o < 400 do local x, z = Centre(G, c); table.insert(o, 1, { x = x, z = z, t = r.arr[c] }); c = r.prev[c] end
    return o
end

-- SPACE (user 2026-12-26: "the middle ... is only valuable because of what you can do with it ... there is so much in front of them they will not be able to push far enough ... you are trading the space in the middle for space near the
-- enemy base"; study 2026-12-26_many_fronts.md, last section; paper version data_2026-12-26_clock/space_time.py): if one of their groups pushed at our base now with all they have, who is stronger at our ring AFTER s after it gets there?
--   own as in Control (without those that are out raiding), nanos ours beside labs, base = Core(our eco), pic as in Control
--   -> { spare = strength that may leave, T = seconds until they are at the ring, ours, theirs (there by then), x, z = the group it is worst for }     nothing known of theirs = nil
--   SEEN: what we know of them counts as at least this much of what we have (not seeing them is not their absence);  BIG: groups under this share of theirs are not a push
M.S = { RING = 1300, BACK = 1.2, AFTER = 10, SEEN = 0.5, BIG = 0.2, REACH = 400, NANO = 7 }
function M.Core(blds)                                                -- the main eco: the biggest patch of our buildings, one point a 300 cell (a patch of mexes in the middle is not the base)
    local best = {}
    for _, g in ipairs(M.Groups(blds, 700)) do if #g > #best then best = g end end
    local seen, out = {}, {}
    for _, b in ipairs(best) do local k = floor(b[1] / 300) * 1000 + floor(b[2] / 300); if not seen[k] then seen[k] = true; out[#out + 1] = { b[1], b[2] } end end
    return out
end
function M.Space(pic, own, nanos, base)
    local P, all, mine, worst = M.S, 0, 0, nil
    for _, e in ipairs(pic.mv) do all = all + e[3] end
    for _, u in ipairs(own) do mine = mine + u[3] end
    if all <= 0 or #base == 0 then return nil end
    local more = max(1, P.SEEN * mine / all)
    local function There(units, ns, x, z, H)
        local w, n = 0, 0
        for q = 1, #units do local u = units[q]; if max(0, sqrt((u[1] - x) ^ 2 + (u[2] - z) ^ 2) - P.REACH) * M.C.ROAD / u[5] <= H then w = w + u[3] end end
        for q = 1, #ns do n = n + max(0, H - max(0, sqrt((ns[q][1] - x) ^ 2 + (ns[q][2] - z) ^ 2) - P.REACH) * M.C.ROAD / 75) end
        return w, n * P.NANO
    end
    for _, g in ipairs(M.Groups(pic.mv, 900)) do
        local s = 0
        for _, e in ipairs(g) do s = s + e[3] end
        if s >= P.BIG * all then
            local x, z, v = Median(g, 1), Median(g, 2), Median(g, 5)
            local bx, bz, bd
            for q = 1, #base do local d = (base[q][1] - x) ^ 2 + (base[q][2] - z) ^ 2; if not bd or d < bd then bx, bz, bd = base[q][1], base[q][2], d end end
            bd = sqrt(bd)
            local k = min(1, P.RING / max(1, bd))
            local px, pz, T = bx + (x - bx) * k, bz + (z - bz) * k, max(0, bd - P.RING) * M.C.ROAD / v
            local a, a2 = There(own, nanos, px, pz, T + P.AFTER)
            local e, e2 = There(pic.mv, pic.nano, px, pz, T + P.AFTER)
            local r = { ours = a + a2, theirs = e * more + e2, T = T, x = x, z = z }
            r.spare = r.ours - P.BACK * r.theirs
            if not worst or r.spare < worst.spare then worst = r end
        end
    end
    return worst
end

-- FRONT (user 2026-12-26: "the control the front gives, part of it is to prevent or make leaks take too much time"; study 2026-12-26_front_control.md; paper version data_2026-12-26_clock/front_control.py)
--   front = our tanks more than RING from our eco.  A raid of NUM of their usual raider may leave now from any group of theirs that big or from their labs; a cell is ours when KEEP x its strength of the front is there first.
--   own as in Control, eco = our eco buildings {{x,z}}, pic as in Control + labs {{x,z}}  ->  { cells = { [cell] = 0 home (within RING of our eco) | 1 ours | 2 theirs | 3 they never get there }, lead = { [cell] = seconds we are there before them },
--     free = seconds to the ring with no front, leaks = { north = {t, way}, south = {t, way} }, front, own = strengths, w = the raid's }
M.F = { RING = 1300, NUM = 8, KEEP = 1.5, REACH = 500, REACT = 3, FREE = 600, W = 272, V = 101 }
function M.Front(G, pic, own, eco, tick)
    local P, H, S = M.F, M.R.HORIZON, 1
    local core = {}
    for _, b in ipairs(eco) do
        local n = 0
        for _, o in ipairs(eco) do if (o[1] - b[1]) ^ 2 + (o[2] - b[2]) ^ 2 <= 1e6 then n = n + 1; if n >= 5 then break end end end
        if n >= 5 then core[#core + 1] = b end
        tick()
    end
    if #core == 0 then core = eco end
    local function Near(x, z, r) for q = 1, #core do local b = core[q]; if (b[1] - x) ^ 2 + (b[2] - z) ^ 2 <= r * r then return true end end return false end
    local front, sf, so, fx, fz = {}, 0, 0, 0, 0
    for _, u in ipairs(own) do
        so = so + u[3]
        if not Near(u[1], u[2], P.RING) then front[#front + 1] = u; sf = sf + u[3]; fx, fz = fx + u[1] * u[3], fz + u[2] * u[3] end
    end
    if sf > 0 then fx, fz = fx / sf, fz / sf
    else local t = {}; for i, b in ipairs(core) do t[i] = b[2] end table.sort(t); fx, fz = G.nx * M.CELL / 2, t[ceil(#t / 2)] or G.nz * M.CELL / 2 end
    local count, most, one, v = {}, 0, P.W, P.V                                              -- their usual raider: the assault unit they have most of
    for _, e in ipairs(pic.mv) do if e[6] then
        local k = e[3] .. "/" .. e[5]
        count[k] = (count[k] or 0) + 1
        if count[k] > most then most, one, v = count[k], e[3], e[5] end
    end end
    local w, from = P.NUM * one, {}
    for _, g in ipairs(M.Groups(pic.mv)) do
        local s = 0
        for _, e in ipairs(g) do s = s + e[3] end
        local x, z = Median(g, 1), Median(g, 2)
        if s >= w and not Near(x, z, P.RING) then from[#from + 1] = { x, z } end
    end
    for _, l in ipairs(pic.labs or {}) do from[#from + 1] = { l[1], l[2] } end
    if pic.Hid then for _, h in ipairs(pic.Hid(w)) do if not Near(h[1], h[2], P.RING * 0.6) then from[#from + 1] = { h[1], h[2] } end end end      -- (#341: places where such a raid may well be though we do not see it)
    local out = { cells = {}, lead = {}, leaks = {}, front = sf, own = so, w = w }
    local goal, shut, none, last = {}, {}, {}, H / S
    local sum = {}
    for c = 1, G.n do
        local x, z = Centre(G, c)
        goal[c], none[c], shut[c] = Near(x, z, P.RING), huge, huge
        if sf >= P.KEEP * w then
            for k = 0, last do sum[k] = 0 end
            for q = 1, #front do
                local u = front[q]
                local d = max(0, sqrt((u[1] - x) ^ 2 + (u[2] - z) ^ 2) - P.REACH) * M.C.ROAD / u[5]
                local k = d > 0 and ceil((d + P.REACT) / S) or 0
                if k <= last then sum[k] = sum[k] + u[3] end
            end
            local s = 0
            for k = 0, last do s = s + sum[k]; if s >= P.KEEP * w then shut[c] = max(0, k * S - 0.5); break end end
        end
        tick()
    end
    if #from == 0 then for c = 1, G.n do out.cells[c] = goal[c] and 0 or 3 end return out end
    local a0 = Reach(G, none, 0, 0, v, tick, from, goal, P.FREE)
    local a, prev = Reach(G, shut, 0, 0, v, tick, from, goal, P.FREE)
    for c = 1, G.n do
        out.cells[c] = goal[c] and 0 or a0[c] == huge and 3 or shut[c] <= a0[c] and 1 or 2
        out.lead[c] = a0[c] < huge and shut[c] < huge and a0[c] - shut[c] or 0
        if goal[c] then
            if a0[c] < (out.free or huge) then out.free = a0[c] end
            if a[c] < huge then
                local way = M.Way(G, { arr = a, prev = prev }, c)
                local z, best = 0, huge
                for _, p in ipairs(way) do if math.abs(p.x - fx) < best then best, z = math.abs(p.x - fx), p.z end end
                local side = z < fz and "north" or "south"
                if not out.leaks[side] or a[c] < out.leaks[side].t then out.leaks[side] = { t = a[c], way = way } end
            end
        end
        tick()
    end
    return out
end

-- VALUE (#355, user 2026-12-27: "what areas matter the most to fight over ... you just try and fight for tiles that are closer to valuable things you don't have control over"; study 2026-12-27_what_is_worth_fighting_over.md)
--   a, b = ours, theirs (ground_picture's Worth): { items = {{x, z, worth, what}}, total, inc (metal/s of the mexes), tanks = {{x, z, metal}} };  heaps = {{x, z, metal}} wrecks
--   everything as a share of what its side has put in ("what percentage of your investment it is, not time").  In it:
--     what stands or drives there: labs, nanos, commander, eco, constructors (value_weights' prices; army and towers only in the total)
--     ROOM  what the side is about to build: GROW x a minute of its mex income (median of 771 side-minutes 2.1; 15-25% of all it has, every minute), on the free ground at the edge of its eco; no ground, no worth
--     wrecks, for us and against them: metal / our total + metal / theirs;  and the wrecks a fight is about to leave where tanks of both stand within ~900: FALL x the smaller side, up to 4,000 of it (1,255 places)
--   heaps = nil: without the wrecks, those to come too (user 2026-12-27: "with reclaim I think it will always say just fight in the same spot")
--   OURS: ours counts a little higher.   A tile is worth the sum of what is near it, all of it at 0, half at 1,300 (their Catapult's reach), nothing from REACH on
--   36 games: where new fights start, among the ground both could contest: middle rank 0.70 (0.5 = chance);  REACH 1,300 / 3,900 / 5,200: 0.67 / 0.71 / 0.63
--   -> { cells = { [cell] = { v, a, b, r (shares near: all, ours, theirs, wrecks), on = { a, b, r, room (shares on the tile itself; a and b without the room to build) } } }, spots = { { x, z, side "a" | "b" | "r", v (share of its side's total there, OURS taken out again), n = { lab =, nano =, eco =, con =, com = }, metal, soon } } }
M.V = { REACH = 2600, OURS = 1.25, GROW = 2.1, FULL = 32, FALL = 0.45, FALL_MAX = 4000, SEEN = 0.5, NEAR = 1500, SPOTS = 5, MIN = 0.015, HEAP = 0.01 }
function M.Value(G, a, b, heaps, tick)
    local P, nx, nz = M.V, G.nx, G.nz
    local function New() local t = {}; for c = 1, G.n do t[c] = 0 end return t end
    local function Box(t, c, r)                                          -- the sum of the cells round c
        local i, j, s = floor((c - 1) / nz), (c - 1) % nz, 0
        for p = max(0, i - r), min(nx - 1, i + r) do for q = max(0, j - r), min(nz - 1, j + r) do s = s + t[p * nz + q + 1] end end
        return s
    end
    local Ta = max(1, a.total + P.GROW * 60 * a.inc)                     -- (with what it builds next, so that the shares add up to 1)
    local Tb = max(1, b.total + P.GROW * 60 * b.inc, P.SEEN * a.total)                         -- (what we know of them is not all they have)
    local raw = { a = New(), b = New(), r = New() }
    local num, metal, soon, built = { a = {}, b = {} }, New(), New(), New()
    local still = { a = New(), b = New() }
    for k, s in pairs({ a = a, b = b }) do
        for _, u in ipairs(s.items) do
            local c = CellOf(G, u[1], u[2])
            raw[k][c] = raw[k][c] + u[3]
            local n = num[k][c]
            if not n then n = {}; num[k][c] = n end
            n[u[4]] = (n[u[4]] or 0) + 1
            if u[4] == "eco" or u[4] == "nano" or u[4] == "lab" then built[c] = built[c] + 1; if u[4] ~= "lab" then still[k][c] = still[k][c] + 1 end end
        end
        tick()
    end
    local room = New()
    for k, s in pairs({ a = a, b = b }) do                               -- where it builds next
        local e, w, sum = New(), {}, 0
        for c = 1, G.n do e[c] = still[k][c] > 0 and 1 or 0 end
        for c = 1, G.n do
            local n = Box(e, c, 1)
            if n > 0 and n < 9 then w[c] = max(0, 1 - built[c] / P.FULL); sum = sum + w[c] end
        end
        for c, q in pairs(w) do local g = q / max(1, sum) * P.GROW * 60 * s.inc; raw[k][c] = raw[k][c] + g; room[c] = room[c] + g / (k == "a" and Ta or Tb) * (k == "a" and 1 or -1) end      -- (room: + ours, - theirs)
        tick()
    end
    for _, h in ipairs(heaps or {}) do local c = CellOf(G, h[1], h[2]); metal[c] = metal[c] + h[3] end
    local ta, tb = New(), New()                                          -- the wrecks to come
    for _, u in ipairs(a.tanks) do local c = CellOf(G, u[1], u[2]); ta[c] = ta[c] + u[3] end
    for _, u in ipairs(b.tanks) do local c = CellOf(G, u[1], u[2]); tb[c] = tb[c] + u[3] end
    local fights = {}
    for c = 1, heaps and G.n or 0 do if ta[c] > 0 and Box(tb, c, 2) > 0 then local m = min(Box(ta, c, 3), Box(tb, c, 3)); if m > 0 then fights[#fights + 1] = { c, m } end end end
    table.sort(fights, function(p, q) if p[2] ~= q[2] then return p[2] > q[2] end return p[1] < q[1] end)
    local function Far(list, x, z) for _, q in ipairs(list) do if (q.x - x) ^ 2 + (q.z - z) ^ 2 < P.NEAR ^ 2 then return false end end return true end
    local at = {}
    for _, f in ipairs(fights) do
        local x, z = Centre(G, f[1])
        if Far(at, x, z) then at[#at + 1] = { x = x, z = z }; soon[f[1]] = P.FALL * min(f[2], P.FALL_MAX) end
    end
    tick()
    local out = { cells = {}, spots = {} }
    for c = 1, G.n do
        raw.a[c], raw.b[c], raw.r[c] = P.OURS * raw.a[c] / Ta, raw.b[c] / Tb, (metal[c] + soon[c]) * (1 / Ta + 1 / Tb)
        out.cells[c] = { v = 0, a = 0, b = 0, r = 0, on = { a = raw.a[c] / P.OURS - max(0, room[c]), b = raw.b[c] - max(0, -room[c]), r = raw.r[c], room = room[c] } }
    end
    local R = floor(P.REACH / M.CELL)
    for c = 1, G.n do
        local a1, b1, r1 = raw.a[c], raw.b[c], raw.r[c]
        if a1 + b1 + r1 > 0 then
            local i, j = floor((c - 1) / nz), (c - 1) % nz
            for p = max(0, i - R), min(nx - 1, i + R) do for q = max(0, j - R), min(nz - 1, j + R) do
                local w = 1 - sqrt((p - i) ^ 2 + (q - j) ^ 2) * M.CELL / P.REACH
                if w > 0 then local o = out.cells[p * nz + q + 1]; o.a, o.b, o.r = o.a + w * a1, o.b + w * b1, o.r + w * r1 end
            end end
            tick()
        end
    end
    for c = 1, G.n do local o = out.cells[c]; o.v = o.a + o.b + o.r end
    for _, k in ipairs({ "a", "b", "r" }) do                              -- the places to name: the most within a cell round them, NEAR apart
        local l, got = {}, {}
        for c = 1, G.n do if raw[k][c] > 0 then local v = Box(raw[k], c, 1); if v >= (k == "r" and P.HEAP or P.MIN) then l[#l + 1] = { c, v, raw[k][c] } end end end
        table.sort(l, function(p, q) if p[2] ~= q[2] then return p[2] > q[2] end if p[3] ~= q[3] then return p[3] > q[3] end return p[1] < q[1] end)
        for _, e in ipairs(l) do
            local x, z = Centre(G, e[1])
            if #got < P.SPOTS and Far(got, x, z) then
                local s = { x = x, z = z, side = k, v = k == "a" and e[2] / P.OURS or e[2], n = {} }
                if k == "r" then s.metal, s.soon = Box(metal, e[1], 1), Box(soon, e[1], 1)
                else
                    local i, j = floor((e[1] - 1) / nz), (e[1] - 1) % nz
                    for p = max(0, i - 1), min(nx - 1, i + 1) do for q = max(0, j - 1), min(nz - 1, j + 1) do for what, n in pairs(num[k][p * nz + q + 1] or {}) do s.n[what] = (s.n[what] or 0) + n end end end
                end
                got[#got + 1] = s; out.spots[#out.spots + 1] = s
            end
        end
        tick()
    end
    return out
end

-- GROWTH (#355, user 2026-12-27: "if I kill the expanding cons over there, they can't build eco ... if you stop enemy expanding the game is over even if you just killed a little bit ... I would nuke the 50% or attack it with artillery but never try and
--   attack there"): where the growth of each side comes from: half by the eco finished there in the last minute, half by its constructors there.  Each side's shares add up to 1.
--   Recorded games: that tells where the next minute's eco goes 0.84 (correlation over the cells), the worth of what stands 0.60;  the eco lead 3 minutes on goes with the constructors killed (0.33), not with the value killed (0.16, and nothing once
--   the constructors are counted);  the user's raid at 10:48 of the second mirror: 78% of what they were short of later was never built, 22% killed.  (growth_where.py, growth_v_value.py, split in the study)
--   a, b as for Value, with new = {{x, z, worth}} the eco finished within the last minute, eco = the worth of all its eco
--   HARD: beside labs that work (a lab with NANOS nanos within NEAR of it, LAB_R from it): counted, named, but not in the glow: for a nuke or artillery, not for tanks
--   -> { cells = { [cell] = { v, a, b, on = { a, b, hard } } }, spots = { { x, z, side, v, cons, hard } }, rate, rate2 = eco added in the last minute / what stood before }
M.GR = { NANOS = 4, NEAR = 600, LAB_R = 800, SPOTS = 6, MIN = 0.06 }
function M.Growth(G, a, b, tick)
    local P, V, nx, nz = M.GR, M.V, G.nx, G.nz
    local function New() local t = {}; for c = 1, G.n do t[c] = 0 end return t end
    local function Box(t, c)
        local i, j, s = floor((c - 1) / nz), (c - 1) % nz, 0
        for p = max(0, i - 1), min(nx - 1, i + 1) do for q = max(0, j - 1), min(nz - 1, j + 1) do s = s + t[p * nz + q + 1] end end
        return s
    end
    local out = { cells = {}, spots = {} }
    for c = 1, G.n do out.cells[c] = { v = 0, a = 0, b = 0, on = { a = 0, b = 0 } } end
    local R = floor(V.REACH / M.CELL)
    for k, s in pairs({ a = a, b = b }) do
        local eco, con, new, labs, nanos = New(), New(), New(), {}, {}
        for _, u in ipairs(s.items) do
            local c = CellOf(G, u[1], u[2])
            if u[4] == "eco" then eco[c] = eco[c] + 1 elseif u[4] == "con" then con[c] = con[c] + 1 elseif u[4] == "lab" then labs[#labs + 1] = u elseif u[4] == "nano" then nanos[#nanos + 1] = u end
        end
        local ns, cs = 0, 0
        for _, u in ipairs(s.new) do local c = CellOf(G, u[1], u[2]); new[c] = new[c] + u[3]; ns = ns + u[3] end
        local got = {}
        for c = 1, G.n do got[c] = con[c] > 0 and Box(eco, c) > 0 and con[c] or 0; cs = cs + got[c] end      -- (constructors with eco beside them: the others are on their way)
        tick()
        if cs == 0 then for c = 1, G.n do got[c] = con[c]; cs = cs + con[c] end end
        local wn, wc = ns > 0 and (cs > 0 and 0.5 or 1) or 0, cs > 0 and (ns > 0 and 0.5 or 1) or 0
        local work = {}
        for _, l in ipairs(labs) do
            local n = 0
            for _, q in ipairs(nanos) do if (q[1] - l[1]) ^ 2 + (q[2] - l[2]) ^ 2 <= P.NEAR ^ 2 then n = n + 1 end end
            if n >= P.NANOS then work[#work + 1] = l end
            tick()
        end
        local raw = {}
        for c = 1, G.n do
            raw[c] = (ns > 0 and wn * new[c] / ns or 0) + (cs > 0 and wc * got[c] / cs or 0)
            if raw[c] > 0 then
                local x, z = Centre(G, c)
                local hard = false
                for _, l in ipairs(work) do if (l[1] - x) ^ 2 + (l[2] - z) ^ 2 <= P.LAB_R ^ 2 then hard = true; break end end
                local o = out.cells[c].on
                o[k], o["hard" .. k] = raw[c], hard
                if not hard or k == "a" then                             -- (ours is worth guarding there too)
                    local i, j, w1 = floor((c - 1) / nz), (c - 1) % nz, raw[c] * (k == "a" and V.OURS or 1)
                    for p = max(0, i - R), min(nx - 1, i + R) do for q = max(0, j - R), min(nz - 1, j + R) do
                        local w = 1 - sqrt((p - i) ^ 2 + (q - j) ^ 2) * M.CELL / V.REACH
                        if w > 0 then local t = out.cells[p * nz + q + 1]; t[k] = t[k] + w * w1; t.v = t.v + w * w1 end
                    end end
                end
            end
            tick()
        end
        -- the places to name: no cell counted twice
        local left, n = {}, 0
        for c = 1, G.n do left[c] = raw[c] end
        while n < P.SPOTS do
            local best, bv
            for c = 1, G.n do if left[c] > 0 then local v = Box(left, c); if not bv or v > bv + 1e-9 or v > bv - 1e-9 and left[c] > left[best] then best, bv = c, v end end end
            if not best or bv < P.MIN then break end
            local i, j = floor((best - 1) / nz), (best - 1) % nz
            local x, z, hv = 0, 0, 0
            local m = Box(con, best)
            for p = max(0, i - 1), min(nx - 1, i + 1) do for q = max(0, j - 1), min(nz - 1, j + 1) do
                local c = p * nz + q + 1
                local cx, cz = Centre(G, c)
                x, z = x + cx * left[c], z + cz * left[c]
                if out.cells[c].on["hard" .. k] then hv = hv + left[c] end
                left[c] = 0
            end end
            n = n + 1; out.spots[#out.spots + 1] = { x = x / bv, z = z / bv, side = k, v = bv, cons = m, hard = hv > bv / 2 }
            tick()
        end
        out[k == "a" and "rate" or "rate2"] = ns / max(1, s.eco - ns)
    end
    return out
end
-- the raid parties of a side: its assault units in groups; rest = all its other tanks, which hold the middle meanwhile.   own as in Raid -> { { units, rest, n, m (metal) } }
function M.Parties(own, least)
    local dive, out = {}, {}
    for _, u in ipairs(own) do if u[6] then dive[#dive + 1] = u end end
    for _, g in ipairs(M.Groups(dive)) do if #g >= (least or 1) then
        local mine, rest, m = {}, {}, 0
        for _, u in ipairs(g) do mine[u] = true; m = m + u[4] end
        for _, u in ipairs(own) do if not mine[u] then rest[#rest + 1] = u end end
        out[#out + 1] = { units = g, rest = rest, n = #g, m = m }
    end end
    return out
end

-- AIMS (#357, user 2026-12-27: "we want to raid the enemy growth and protect our own"; study 2026-12-27_what_is_worth_fighting_over.md, "Growth and raid"): Growth x Raid, both ways.
--   gr = Growth's answer;  us, them = { groups = Parties, res = Raid's second answer for them, air = function(x, z, n) -> the other side's Shurikens can stop n tanks there }
--   open = a party of N or more gets there and has OPEN s before it is outgunned.  The places by working labs are left out, on both sides (tanks do not go in there).
--   go: the most growth for the way (share / (seconds there + WAY)).   guard: the soonest first (36 games: of the places that grow, the NEAREST is the one that is hit, 0.76; the one that grows most 0.56)
--   openB, openA = the share of their growth open to us, of ours to them.  36 games, 1,250 moments: does an attack kill eco or constructors there in the next 90 s?  0.71 told by it;  10%+ open: 38%, less: 12%
--   -> { on = { [cell] = { v, side, open, air, hard } }, go = { { x, z, v, eta, open, air, cons, cell, r } }, guard = { the same }, openA, openB, reach = { [cell] = 1 ours can go there | 2 theirs | 3 both } }
M.AIM = { N = 3, OPEN = 8, WAY = 20, SPOTS = 3, MIN = 0.04, STUN = 1.1 }
function M.Aims(G, gr, us, them, tick)
    local P, nx, nz = M.AIM, G.nx, G.nz
    local out = { on = {}, go = {}, guard = {}, reach = {}, openA = 0, openB = 0 }
    for c = 1, G.n do out.reach[c] = 0 end
    for k, S in pairs({ b = us, a = them }) do                           -- (we go for b's growth, they for a's)
        local eta, open, who, raw = {}, {}, {}, {}
        for c = 1, G.n do
            raw[c] = 0
            for q, r in ipairs(S.res) do
                local t = r.arr[c]
                local o = t < huge and min(M.R.STAY, r.shut[c] - t) or 0
                if o >= P.OPEN and (not eta[c] or t < eta[c]) then eta[c], open[c], who[c] = t, o, q end
            end
            if eta[c] then out.reach[c] = out.reach[c] + (k == "b" and 1 or 2) end
            local on = gr.cells[c].on
            if on[k] > 0 then
                local hard = on["hard" .. k] or false
                local e = { v = on[k], side = k, hard = hard, open = eta[c] ~= nil and not hard }
                if e.open then
                    local x, z = Centre(G, c)
                    raw[c] = on[k]; e.air = S.air ~= nil and S.air(x, z, S.groups[who[c]].n) or false
                    if k == "b" then out.openB = out.openB + on[k] else out.openA = out.openA + on[k] end
                end
                if not out.on[c] or out.on[c].v < e.v then out.on[c] = e end
            end
            tick()
        end
        local list, left = k == "b" and out.go or out.guard, raw
        while #list < P.SPOTS do
            local best, bs, bv
            for c = 1, G.n do if left[c] > 0 then
                local i, j, v = floor((c - 1) / nz), (c - 1) % nz, 0
                for p = max(0, i - 1), min(nx - 1, i + 1) do for q = max(0, j - 1), min(nz - 1, j + 1) do v = v + left[p * nz + q + 1] end end
                if v >= P.MIN then
                    local s = k == "b" and v / (eta[c] + P.WAY) or 1 / (eta[c] + P.WAY) + 1e-6 * v
                    if not bs or s > bs + 1e-12 then best, bs, bv = c, s, v end
                end
            end end
            if not best then break end
            local x, z = Centre(G, best)
            list[#list + 1] = { x = x, z = z, v = bv, eta = eta[best], open = open[best], air = out.on[best] and out.on[best].air or false, cell = best, r = S.res[who[best]], n = S.groups[who[best]].n }
            local i, j = floor((best - 1) / nz), (best - 1) % nz
            for p = max(0, i - 1), min(nx - 1, i + 1) do for q = max(0, j - 1), min(nz - 1, j + 1) do left[p * nz + q + 1] = 0 end end
            tick()
        end
    end
    return out
end
return M
