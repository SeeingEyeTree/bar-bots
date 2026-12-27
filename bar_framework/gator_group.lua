-- bar_framework/gator_group.lua  (early_pair's GROUP: the opening's Gators as ONE group; off by default)
-- User 2026-12-23: "We want our army to fight as one group since it is so small and we want to fight slow ... The gators should join the things the scouts are actively
-- killing ... avoid the commander at the start ... There would only be one target since the army is so small ... You pull units at the front of the reinforce line back if
-- enemy units are engaging them.  You pull the front units back to the reinforce to group them up ... If they try and run by our units we go to attack their base on the side
-- the commander is not on ... only use scouts and 1 gator to do the small attack from multiple angles."
--   Until now every five Gators were a squad that circled the enemy base alone (early_pair TOUR), whatever side the commander stood on.
--   clusters   the lead units (Gators) within LINK of each other.  The BODY = the one worth most; the others are the reinforcement line.
--   target     one, for the body: an enemy building / con on the edge of their base (EDGE_IN), not within COM_R of the commander, with safe firing spots; one a scout
--              squad is killing counts SCOUT_K x.  Never further in.  (user, same day: "The early gators can only trim around the edges of the enemy base but try not to
--              let them expand all that much.  You want to find the least defended area and try and make them defend it"): what is known to defend a place (units,
--              towers, within DEF_R) divides its score, a place the group cannot win is left for the next weakest, the newest ground (furthest out) and cons first.
--   back off   known enemy units within FOE_R of the target or the body worth more than ours / START: BACK elmos off their base toward our reinforcements, never
--              behind MID of the way.  On again when ours / GO of it.
--   elsewhere  held off for ELSE_S at one place: everything within ELSE_R of it counts ELSE_K x for ELSE_FOR s, so the next weakest edge is tried (games vsa / spt1n:
--              10-40 s in front of one defended mex).
--   fight      in sight and ours >= START x theirs (kept to KEEP): the module's focus fire; the scout squads within LEND_R come and flank.  Enemies that are already
--              past the body are left to the reinforcements.
--   contested  weaker than what is in sight: back to the nearest cluster behind, else toward home.  The same for a reinforcement; with nothing in sight it goes to the body.
--   regroup    a body of under FORM near their base with another group within FORM_R behind it drives back to that one (it comes on meanwhile), nobody stands and waits.
--   spotters   SPOT scouts drive SPOT_AHEAD in front of the body, SPOT_SIDE apart (a Gator sees 330, a Pounder shoots 315, a Rascal sees 600).
--   solo       one Gator goes with the scouts (a tour squad of its own).
-- { LINK = 450, COM_R = 750, EDGE_IN = 450, SCOUT_K = 3, START = 1.2, KEEP = 0.85, GO = 1.5, FOE_R = 1500, FOE_S = 20, BACK = 900, MID = 0.55, LEND_R = 900, SOLO = 6 }
-- User 2026-12-24 (game wr2n; all off by default):
--   GROUP_FIGHT  "Only group up for fights": the regroup only while what is known near is not beaten GO x over (4:18: the last Grunt dead, nothing known, the body drove back 14 s; their next unit 4:37)
--   SLOW_R       "try to go around them": slow units (Pounders, under 50) are known to defend only within this of a place, and in sight they count only near their range; KEEP_OFF keeps us outside it
--   KEEP_CLEAR   a foe in a no-go circle, about even with us and nearly in range: back, not "hold off" (5:00: 27 v 27, neither rule fired, 4 Gators died there)
--   SPOT_ONE     the first spotter comes before the scouts' own raids
--   Brutes in it (user 2026-12-24: "Give the brutes to what ever raid logic you are using ... mostly the same logic as gators"): a PLAN squad with LEAD = "corraid" puts them in the same group.
--   ROW_N        this many side by side at most, then the next row (60 apart, rows 90 apart)
--   PER          this many units a target on a raid; the rest take the next ones within PER_R
--   DEEP         a body worth this much (in Rascals; a Gator 7, a Brute 13) with DEEP_K x what is known at a target may go in past EDGE_IN
--   WAY          (user 2026-12-24, #203: "look for whatever is easiest to kill and move units on a path that might get them there") targets are ranked by the way round the enemy (open_way.lua), not the
--                straight line, and driven to over it; nanos count (early_pair NANOS); what is as good as undefended (known x OPEN under ours) may lie further in than the edge
--   CHASE        a body of more units than this drives at no constructor that moves; none of any size at one that FLIES (game ow1n 12:00-14:30: 60-98 Brutes behind air cons, 19 of 240 s spent on buildings)
--   DIVE         (user 2026-12-24, #208: "It has 15k av to 1.8k av and its units are on the other side of the map ... You need to find when to dive and go in"; ow1n 10:00: 21.3k ground v 1.0k, 22k of
--                their eco with no tower within 700, 0.1k of ours in range of any) a body worth MIN and K x what is known at a place goes in there: the place (CELL) with the most worth for the way and the
--                resistance, labs and nanos too; the commander counts COM_V for a body worth COM.  Nano and commander circles do not hold it, and it stops for nobody worth under 1 / PASS of it (they shoot
--                on the move).  Over when it is under OFF x MIN or under OFF x K times what is known round it.
--   TRACE        a lost Gator's last seconds, one row
--   TRAIL        { K, MIN_S, OUT, SAME } (nil = off; 2026-12-24, #266, user: "it was over chaseing it had like 8 gators following 2 that were at half hp"; 5:36-6:36 of that game: eight Gators 350-470
--                behind two hurt ones for a minute, same speed, range 230).  An enemy driving away from a group at SAME x its speed or more, out of range by OUT, for MIN_S seconds is not caught from
--                behind: the nearest units worth K x the runaways stay on them (together, whatever group they are in), the others go on with what they were doing.  One that stops is a fight again.
--   AIR { ACT, R, N, FIG_R, GO, MAX_S, REST_S }  (nil = off; user 2026-12-26, #284: "you can't go forward when you know there is enemy air and you have no respons to it" / "pull them back so even
--                if they do die the recalim is closer to yout side"): N or more air-to-ground of theirs within R of the body, more than its own AA deals with (air_cover.lua) and fewer than GO x half of
--                all their aircraft there in fighters of ours within FIG_R: "bare".  ACT: the body steps back toward home while it is, MAX_S seconds at most, then not again for REST_S; past MID of
--                the way home it stays.  Without ACT only the "bare" rows (seconds bare, units it had and has)
--   MAPS { ground_maps.lua's options }   (nil = off; user 2026-12-26, #315 #316, Blitz game 9:36: "the raid map sees a good path that I missed ... the bot just sends them at the labs and the window closes" /
--                "the best raid targets are always just the edges of where the enemy eco is"): the body's place and way come from the raid map: the edge of their eco that is still open when it GETS there
--                (every unit of theirs at its own speed, what their labs add), left when it shuts, never beside their labs.  DIVE's own choice counts only for their commander and FINISH.  Nothing open: no
--                target on ground the control map gives to them; with none left, to the ground of ours that is furthest forward.
-- [EP] "body" rows.
--   MAPS.LINE   (false = off; #319, user 2026-12-26, a guard that called 56 tanks back from the front: "units need to be on the edge of where they are allowed to be, and respond if the enemy is trying to go
--                around but never chase"): for each group of theirs on its way to our base, the place where it would come onto our ground; no more of the front than it is worth goes there along the edge, only
--                units that are there before it, SHARE of the front at most.  They stand across its way, fight what comes within HOLD_R of the place, give ground if it is stronger, and run after nothing.
--   MAPS.SPARE  (false = off; #319, user 2026-12-26: "you can't have army value doing nothing, not covering a raid, creating pressure, raiding"; "standing in an area you control changes nothing, but fighting at the
--                edge can expand your map control and have more chances to raid"; game 4 10:27-11:15: the raid map sent the WHOLE main group at five buildings, through 40 of theirs, and the edge was left): the body
--                stays on the edge and never dives by the raid map (their commander and FINISH stay DiveAt's).  A party of the units it does NOT need there raids: what is over HOLD x their strength within R of
--                the body, SHARE of the body and MAX units at most, MIN strength to go; the raid map is made for the party, the rest pins.  No place open any more = they are the body's again.
local M = {}
--                KEEP_S: a place that shuts on the way is not given up for this long, unless more than KEEP_W x the party is within 900 of it (game 6: 5 of 8 parties were called off within 9 s)
--                SPARE = { ... } over these numbers.  SPACE (false = off; #339, user 2026-12-26: "you are trading the space in the middle for space near the enemy base"): not HOLD x what stands at the front, but what we could
--                do without at our own ring if they all pushed now (ground_math Space); the front may be outnumbered while they are out.  N = parties out at once, GAP_S apart, each at another spot (APART): a raid is never
--                reinforced, the next one is cut from the front.  DEEP: this far from the body and cut off, a raid goes on killing instead of driving home through them.
M.SPARE = { SPACE = false, N = 1, GAP_S = 0, APART = 2000, DEEP = 2500, HOLD = 1.2, R = 2500, SHARE = 0.4, MAX = 14, MIN = 1500, LEFT = 3, KEEP_S = 12, KEEP_W = 1.5 }
-- SMALL (game 6, 8:00-14:00: 174 of the 190 s the whole main group stood in a fight began with less than a fifth of its strength in sight, up to 2,900 behind the edge): less than 1/SMALL of ours in sight = the nearest
-- units worth SMALL_K x it deal with it, the others go on to the edge
M.LINE = { SMALL = 5, SMALL_K = 2, NEAR = 900, SHARE = 0.5, LATE_S = 1, K = 1.1, HOLD_R = 900, STAY_S = 4 }
M.DEFAULTS = { MAPS = false, AIR = false, LINK = 450, COM_R = 750, EDGE_IN = 450, SCOUT_K = 3, START = 1.2, KEEP = 0.85, GO = 1.5, FOE_R = 1500, FOE_S = 20, BACK = 900, MID = 0.55, LEND_R = 900,
               FORM = 4, FORM_R = 2500, DEF_R = 1100, DEF_K = 3, OUT_K = 1, SOLO = 6, SPOT = 2, SPOT_AHEAD = 420, SPOT_SIDE = 260, STICKY = 1.5, PAST = 500, SAY_S = 15, ELSE_S = 6, ELSE_R = 900, ELSE_FOR = 40, ELSE_K = 0.1,
               GROUP_FIGHT = false, SLOW_R = false, KEEP_CLEAR = false, SPOT_ONE = false, TRACE = false, ROW_N = 14, PER = 8, PER_R = 900, DEEP = false, DEEP_K = 2, WAY = false, OPEN = 4, WHOLE_R = false, TRAIL = false, CHASE = false, DIVE = false, FREE = false, SPLIT = false }
--   WHOLE_R (nil = off; 2026-12-24, #248): where to go is judged with every unit of the body within this of its middle.  Weigh counts those within SIGHT_R (800), right for a fight in sight; a body of 60-90 is a
--              long chain, so it knew 37-47% (median) of itself in the games it led most (ln13, ln15, lo1w, lp1b) and found every place "defended": lp1b 10:06-14:08, from mex to mex behind their base
--   SPLIT { split_off.lua's options }   (user 2026-12-24: "You want one big group but you can split off 4 to go kill 1 llt ... or 1 unit to go kill a mex with nothing around it"): small teams at other angles;
--              with it the group drives back to another one (regroup) only from a fight in sight it would lose
--   FREE { R, K, BACK }   (user 2026-12-24: "It pull back army units when the enemy had zero army units"): a group further on than the body does not drive back to it while what is known round it,
--              x K, is no more than it is worth: it kills what stands nearest within R, else waits there for the body, which comes on.  BACK: this much nearer to home counts as "behind"
M.FREE = { R = 3000, K = 1.5, BACK = 300 }
M.DIVE = { MIN = 150, K = 3, OFF = 0.6, STAY = 0.4, PASS = 6, CELL = 500, DEF_R = 900, COM = 250, COM_V = 15000, COM_S = 30, NANO_W = 3, LAB_W = 1.5, STICKY = 1.6, REACH = 700, HIT_R = 900,
           NEAR = 3000, LEAD = 2,            -- without LEAD x their army (what the enemy model makes of it, or what is known, the larger) only a place this near (dv2n: seven dives, all at the far side of their base)
           -- HOLD (nil = off; 2026-12-24, ln4: 24.6k ground v 5.9k at 11:00; 53 units dived at 10 buildings 1,157 away, 20 s later at others 4,845 away behind the base, 14 s later at a third place; none
           -- reached, theirs 26k at 13:00): the place a dive goes to stays while HOLD of what stood there still does and it is not too strong.  FAR (nil = 1): the power the way counts with
           HOLD = nil, FAR = nil,
           -- HUNT { R, N, LEAD_S } (nil = off; 2026-12-24, lk1w 18:37-20:08, #235: 34-82 units "dived" at the commander for 90 s and he kept every hp: they trailed 690-880 behind him, sent into rows of 14 at
           -- where he had been, stopping for every Gator): with him the place of the dive, N or more units within R of him drive each straight at where he will be in LEAD_S and shoot at nothing else
           -- COM_LEAD { K, MIN, S } (nil = off; #235, lk2w: 60-140k of army v 12-22k and never at him, the body itself was worth 150-230): with K x their army a body worth MIN is enough (not COM), and a
           -- sighting S seconds old will do
           HUNT = nil, COM_LEAD = nil,
           -- MAXD (nil = off; 2026-12-24, #245): no building further than this along the way.  17 dives of 3500+ in ten games, 81 s each: 245k aimed at, 23k of it gone after, 166k of Gators / Brutes lost,
           -- all round their base to the wind field behind it.  (Their commander is worth any way.)
           -- ALLY { UNITS, R } (nil = off; #245): our slow guns (the Banishers' groups) within R of the place, or of the body, count with the body: lo1w 14:00, 17 Banishers stood before the labs the body
           -- found too strong by itself, and it drove off to the far side
           MAXD = nil, ALLY = nil,
           -- STAY: a dive under way goes on (K x this = 1.2 to one, what a fight starts at) while the body or the place it is going to is no worse; another place needs K x OFF.
           -- 45 dive ends in six games (2026-12-24): 29 of them at 1.5-1.8 to one, i.e. out of fights we were winning.
           COME_R = 3500, COME_S = 90 }      -- COME_R: their moving units this near the place count too, less the further off (they come to meet us); COME_S: seen this lately

-- X: early_pair's own helpers { C, EI, MM, Dist, Need, HpFrac, Weigh, FightStep, Move, SetTarget, SafeRing, Spread, TargetWeight, Ring, Log, squads, squadOf, guards }
function M.New(X, cfg)
    local G = {}
    for k, v in pairs(M.DEFAULTS) do G[k] = v end
    for k, v in pairs(type(cfg) == "table" and cfg or {}) do
        if M.DEFAULTS[k] == nil then Spring.Echo("[EP] GROUP option '" .. tostring(k) .. "' is not one (typo?)") end
        G[k] = v
    end
    if G.DIVE then local d = {}; for k, v in pairs(M.DIVE) do d[k] = v end; for k, v in pairs(type(G.DIVE) == "table" and G.DIVE or {}) do d[k] = v end; G.DIVE = d end
    if G.FREE then local d = {}; for k, v in pairs(M.FREE) do d[k] = v end; for k, v in pairs(type(G.FREE) == "table" and G.FREE or {}) do d[k] = v end; G.FREE = d end
    local C, EI, MM, Dist = X.C, X.EI, X.MM, X.Dist
    local P = { lent = {}, inBody = {}, fights = {} }
    local tried, offF = {}, nil                                         -- (elsewhere: places that made us hold off, { x, z, till })
    P.trace = {}
    function P.Lost(frame, uid)
        local t = P.trace[uid]
        if t then X.Log(frame, "lead %d lost, its last %d looks: %s", uid, #t, table.concat(t, " | ")); P.trace[uid] = nil end
    end
    -- WAR (2026-12-24, war_state.lua; unit_runtime WAR, off: every answer is 0): the body posts what it does, and what of ours fights beside it (Banishers, Brutes of another
    -- owner, the forward cons' guns) counts in what it dares
    local WST = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua")
    local ZI = VFS.Include("LuaUI/Widgets/bar_framework/zone_index.lua")
    local NV = C.MICRO and C.MICRO.NEED_VALUE or 20
    local function Beside(frame, c, x, z)
        local W = WST.Get(WG)
        if not W.On() then return 0 end
        local mine = c.uids
        if not mine then mine = {}; for _, u in ipairs(c.list) do mine[u.uid] = true end; c.uids = mine end
        local _, p = W.Allies(frame, { key = "gators", x = x, z = z, mine = function(uid) return mine[uid] end })
        return (p.near + p.static) / NV
    end
    local AC = G.AIR and VFS.Include("LuaUI/Widgets/bar_framework/air_cover.lua")
    local bare = { s = 0, n = 0, lost = 0 }
    local PHASE = { fight = "fight", strike = "fight", raid = "fight", dive = "go", to = "go", go = "go", ["hold off"] = "hold", front = "go", regroup = "form", back = "back", join = "form" }
    local function Tell(frame, c, isBody, i)
        local W = WST.Get(WG)
        if not W.On() or #c.list == 0 then return end
        local units, v, sp = {}, 0, nil
        for _, u in ipairs(c.list) do
            units[u.uid] = true
            local d = UnitDefs[u.d or Spring.GetUnitDefID(u.uid) or -1]
            if d then v = v + ((d.metalCost or 0) + (d.energyCost or 0) / 70) * X.HpFrac(u.uid); if not sp or (d.speed or 60) < sp then sp = d.speed end end
        end
        local at = isBody and (c.now == "dive" and P.dive or (c.now == "to" or c.now == "raid") and target) or not isBody and c.now == "join" and P.body or c
        W.Post(isBody and "gators" or "gators:" .. i, { owner = "gator_group", strike = isBody, phase = PHASE[c.now] or "go", x = c.x, z = c.z, tx = at.x, tz = at.z, value = v, speed = sp, units = units }, frame)
    end
    local function Lean(x, z) return WST.Get(WG).Pull(x, z, "ground", "gators") end
    local target, com, backing, sayF, mode0, solo = nil, nil, false, -1e9, nil, nil
    local GMAP = G.MAPS and VFS.Include("LuaUI/Widgets/bar_framework/ground_maps.lua").New{ WG = WG, teamID = Spring.GetMyTeamID(), allyID = Spring.GetMyAllyTeamID(), MM = MM, cfg = type(G.MAPS) == "table" and G.MAPS or nil } or nil
    if type(G.MAPS) == "table" and G.MAPS.SPARE then
        P.SP = {}
        for k, v in pairs(M.SPARE) do P.SP[k] = v end
        for k, v in pairs(type(G.MAPS.SPARE) == "table" and G.MAPS.SPARE or {}) do if M.SPARE[k] == nil then Spring.Echo("[EP] SPARE option '" .. tostring(k) .. "' is not one (typo?)") end P.SP[k] = v end
    end
    local gapS, gapN = 0, 0
    local smallS = 0                                                 -- (MAPS.LINE: seconds with part of the body on a few)
    local tally = { f = 0 }                                          -- (MAPS: looks a minute by what the body did)
    function P.Maps(frame) if GMAP then GMAP.Step(frame) end end
    function P.FoeDead(uid) if GMAP then GMAP.Dead(uid) end end

    local SO = G.SPLIT and VFS.Include("LuaUI/Widgets/bar_framework/split_off.lua") or nil
    local soH = {}
    if SO then SO = SO.New(X, soH, G.SPLIT) end
    local function Units()
        local out = {}
        for _, sq in ipairs(X.squads) do
            if sq.lead and not sq.play and not sq.solo then
                for uid in pairs(sq.units) do
                    local x, _, z = Spring.GetUnitPosition(uid)
                    if not x then sq.units[uid] = nil
                    elseif not X.guards.units[uid] and not (SO and SO.Has(uid)) and X.LEADS[Spring.GetUnitDefID(uid)] then
                        local d = Spring.GetUnitDefID(uid)
                        out[#out + 1] = { uid = uid, x = x, z = z, d = d, v = X.Need(d) * X.HpFrac(uid), sq = sq }
                    end
                end
            end
        end
        table.sort(out, function(p, q) return p.uid < q.uid end)
        return out
    end
    local runs, trailOn, TR = {}, {}, { ch = 0, go = 0, f = 0 }      -- TRAIL: [enemy] = { f0, f }; [enemy] = what is behind it this step; unit-seconds
    -- every enemy this group could fight drives away from it and is out of range -> the group's units that stay behind them, the others
    local function Trail(frame, c, foes, need)
        local R = G.TRAIL
        local sp = (UnitDefs[c.lead] or {}).speed or 60
        local n, T, all = 0, nil, true
        for _, e in ipairs(foes) do
            if not e.covered then
                local vx, _, vz = Spring.GetUnitVelocity(e.uid)
                local out = false
                if vx and not X.Stunned(e.uid) then
                    vx, vz = vx * 30, vz * 30
                    local s = math.sqrt(vx * vx + vz * vz)
                    local bd, bu
                    for _, u in ipairs(c.list) do local d = Dist(u.x, u.z, e.x, e.z); if not bd or d < bd then bd, bu = d, u end end
                    out = bu and s >= (R.SAME or 0.85) * sp and bd > ((UnitDefs[bu.d] or {}).maxWeaponRange or 230) + (R.OUT or 40) and (e.x - bu.x) * vx + (e.z - bu.z) * vz > 0.3 * bd * s
                end
                local r = runs[e.uid]
                if out then
                    if not r or frame - r.f > 45 then r = { f0 = frame }; runs[e.uid] = r end
                    r.f = frame
                    if frame - r.f0 < (R.MIN_S or 3) * 30 then all = false end
                    n = n + 1
                    if not T then T = e end
                else runs[e.uid] = nil; all = false end
            end
        end
        if not all or n == 0 then return nil end
        local want = (R.K or 1.2) * need - (trailOn[T.uid] or 0)
        table.sort(c.list, function(p, q) local a, b = Dist(p.x, p.z, T.x, T.z), Dist(q.x, q.z, T.x, T.z); if a ~= b then return a < b end return p.uid < q.uid end)
        local on, rest, v = {}, {}, 0
        for _, u in ipairs(c.list) do if v < want then on[#on + 1] = u; v = v + u.v else rest[#rest + 1] = u end end
        for _, e in ipairs(foes) do trailOn[e.uid] = (trailOn[e.uid] or 0) + v end
        TR.ch, TR.go = TR.ch + #on, TR.go + #rest
        if #rest == 0 then return nil end
        if frame - (TR.sayF or -1e9) >= 300 then TR.sayF = frame; X.Log(frame, "TRAIL: %d runaways worth %.0f at %.0f,%.0f are not caught from behind: %d stay on them, %d go on", n, need, T.x, T.z, #on, #rest) end
        return on, rest, T
    end
    local function Clusters(units)
        local list, seen = {}, {}
        for i, u in ipairs(units) do
            if not seen[i] then
                seen[i] = true
                local c, open = { list = {}, x = 0, z = 0, v = 0, held = 0, lead = u.d }, { u }
                while #open > 0 do
                    local q = table.remove(open)
                    c.list[#c.list + 1] = q; c.x, c.z, c.v = c.x + q.x, c.z + q.z, c.v + q.v
                    if P.inBody[q.uid] then c.held = c.held + 1 end
                    for j, w in ipairs(units) do
                        if not seen[j] and Dist(q.x, q.z, w.x, w.z) <= G.LINK then seen[j] = true; open[#open + 1] = w end
                    end
                end
                c.x, c.z = c.x / #c.list, c.z / #c.list
                local over = 0
                for _, q in ipairs(c.list) do if X.Outranges(q.d) then over = over + q.v end end
                c.outrange = over >= 0.5 * c.v
                list[#list + 1] = c
            end
        end
        return list
    end
    local function Slow(defID) return ((UnitDefs[defID] or {}).speed or 0) > 0 and UnitDefs[defID].speed < 50 end
    -- what is known of theirs round a place (no scouts, no commander: the zones keep us off it), in Need
    local kn = {}                                                   -- (who counts, once a frame: Pick and DiveAt ask for ~100 places)
    local function Known(frame, x, z, r)
        if kn.f ~= frame or kn.v ~= EI.Version() then
            kn = { f = frame, v = EI.Version() }
            for _, rec in ipairs(EI.ArmedRecords()) do
                local c = rec.c
                if c.hitsGnd and not c.aaOnly and not c.scout and not c.commander and not (UnitDefs[rec.defID] or {}).canFly and (not c.mobile or frame - rec.frame <= G.FOE_S * 30) then
                    kn[#kn + 1] = { x = rec.x, z = rec.z, need = X.Need(rec.defID), slow = G.SLOW_R and c.mobile and Slow(rec.defID) or false }
                end
            end
        end
        local n = 0
        for i = 1, #kn do
            local e = kn[i]
            if Dist(e.x, e.z, x, z) <= (e.slow and math.min(r, G.SLOW_R) or r) then n = n + e.need end
        end
        return n
    end
    local OW = G.WAY and VFS.Include("LuaUI/Widgets/bar_framework/open_way.lua")
    local fld
    local function Pick(frame, body, ours, zones, blasts)
        local way = G.WAY and X.Way()
        if way and (not fld or frame - fld.f >= 60 or Dist(fld.x, fld.z, body.x, body.z) > 500) then fld = way.Field(frame, body.x, body.z, ours) end
        local rg = X.Ring(frame, zones)
        local cells = {}                                               -- (what defends a place, once per 400 x 400 cell)
        local function Def(x, z)
            local k = math.floor(x / 400) * 1000 + math.floor(z / 400)
            if not cells[k] then cells[k] = Known(frame, (math.floor(x / 400) + 0.5) * 400, (math.floor(z / 400) + 0.5) * 400, G.DEF_R) end
            return cells[k]
        end
        local fireR = 230 * C.FIRE_FRAC
        local best, bs, bspots
        -- (once for all their buildings: where the scout squads are at work, and the strikes the others are on -- ~1,000 buildings x 50 squads x 80 ops made this 0.2 s in one frame)
        local aims, Lean = {}, WST.Get(WG).Puller("ground", "gators")
        for _, sq in ipairs(X.squads) do if sq.aim and not sq.lead and next(sq.units) then aims[#aims + 1] = { x = sq.aim.x, z = sq.aim.z, r = 500 } end end
        for _, rec in ipairs(EI.EcoRecords()) do
            local w = X.TargetWeight(rec.c, G.WAY)
            if w > 0 and GMAP and GMAP.Known() and GMAP.Tone(rec.x, rec.z) <= 0 then w = 0 end     -- (MAPS: only on ground that is ours if both sides go there; 8:14 of the first game: 27 units sent at a wind behind their base)
            if G.CHASE and rec.c.mobile and (#body.list > G.CHASE or (UnitDefs[rec.defID] or {}).canFly) then w = 0 end
            if w > 0 and (not rec.c.mobile or frame - rec.frame <= 90) and Dist(rec.x, rec.z, rg.x, rg.z) <= 4000 and not (com and Dist(rec.x, rec.z, com.x, com.z) < G.COM_R) then
                local i = math.floor((math.atan2(rec.z - rg.z, rec.x - rg.x) % (2 * math.pi)) / (2 * math.pi) * C.TOUR.SECT) % C.TOUR.SECT
                local deep = rg[i] and Dist(rg[i].x, rg[i].z, rg.x, rg.z) - Dist(rec.x, rec.z, rg.x, rg.z) or 0
                local def = Def(rec.x, rec.z)
                local far = Dist(body.x, body.z, rec.x, rec.z)
                if way then far = fld.Cost(rec.x, rec.z) or 4 * far + 6000 end
                local s = w * rec.c.value / (far + 1500) / (1 + G.DEF_K * def / math.max(1, ours)) * (1 + G.OUT_K * math.max(0, Dist(rec.x, rec.z, rg.x, rg.z) - 700) / 1000)
                if def * G.START > ours then s = s * 0.05 end
                for _, a in ipairs(ZI.At(aims, rec.x, rec.z)) do       -- what the scouts are killing
                    if Dist(a.x, a.z, rec.x, rec.z) <= 500 then s = s * G.SCOUT_K; break end
                end
                if com then s = s * math.max(0.2, math.min(1, (Dist(rec.x, rec.z, com.x, com.z) - 600) / 1600)) end
                local shut = false
                for _, t in ipairs(tried) do if Dist(rec.x, rec.z, t.x, t.z) < G.ELSE_R then shut = true; break end end
                s = s * Lean(rec.x, rec.z)                             -- (WAR: where the others go too)
                if shut then s = s * G.ELSE_K
                elseif target and target.uid == rec.uid then s = s * G.STICKY elseif target and Dist(rec.x, rec.z, target.x, target.z) < 500 then s = s * 1.2 end
                if (not bs or s > bs) and (deep <= G.EDGE_IN + C.TOUR.OUT or G.DEEP and ours >= G.DEEP and ours >= G.DEEP_K * def or way and def * G.OPEN <= ours) then
                    local spots = X.SafeRing(zones, blasts, rec.x, rec.z, fireR)
                    if #spots > 0 then best, bs, bspots = rec, s, spots end
                end
            end
        end
        return best, bspots
    end
    -- DIVE: what of theirs can come to meet us at a place: { x, z, need } of every moving unit known (Known counts those within DEF_R)
    local function Movers(frame)
        local out = {}
        for _, rec in ipairs(EI.ArmedRecords()) do
            local c = rec.c
            if c.mobile and c.hitsGnd and not c.aaOnly and not c.scout and not c.commander and not (UnitDefs[rec.defID] or {}).canFly and frame - rec.frame <= G.DIVE.COME_S * 30 then
                out[#out + 1] = { x = rec.x, z = rec.z, need = X.Need(rec.defID) }
            end
        end
        return out
    end
    local function Come(movers, x, z)
        local D, n = G.DIVE, 0
        for _, m in ipairs(movers) do
            local d = Dist(m.x, m.z, x, z)
            if d > D.DEF_R and d < D.COME_R then n = n + m.need * (D.COME_R - d) / (D.COME_R - D.DEF_R) end
        end
        return n
    end
    -- ALLY: what our slow guns near a place are worth, in the body's own measure
    local guns
    local function Ally(frame, x, z)
        local A = G.DIVE.ALLY
        if not A then return 0 end
        if P.cur and WST.Get(WG).On() then return Beside(frame, P.cur, x, z) end
        if not guns or frame - guns.f >= 45 then
            guns = { f = frame }
            local ids = {}
            for name in pairs(A.UNITS or {}) do local d = (UnitDefNames or {})[name]; if d then ids[#ids + 1] = d.id end end
            for _, uid in ipairs(#ids > 0 and Spring.GetTeamUnitsByDefs(Spring.GetMyTeamID(), ids) or {}) do
                local gx, _, gz = Spring.GetUnitPosition(uid)
                if gx and not Spring.GetUnitIsBeingBuilt(uid) then guns[#guns + 1] = { x = gx, z = gz, v = X.Need(Spring.GetUnitDefID(uid)) * X.HpFrac(uid) } end
            end
        end
        local v, R = 0, A.R or 1300
        for _, g in ipairs(guns) do if Dist(g.x, g.z, x, z) <= R then v = v + g.v end end
        return v
    end
    -- DIVE: the place to go in at, or nil: { x, z, v, def, name, com }
    local dfld
    local function DiveAt(frame, body, ours)
        local D, way = G.DIVE, X.Way()
        if not way or ours < D.MIN * (P.dive and D.OFF or 1) then return end
        local k = D.K * (P.dive and D.OFF or 1)
        if Known(frame, body.x, body.z, D.DEF_R) * (P.dive and D.K * D.STAY or k) > ours + Ally(frame, body.x, body.z) then return end
        if not dfld or frame - dfld.f >= 60 or Dist(dfld.x, dfld.z, body.x, body.z) > 500 then dfld = way.Field(frame, body.x, body.z, ours, true) end
        local cells = {}
        for _, rec in ipairs(EI.EcoRecords()) do
            local c = rec.c
            if not c.mobile then
                local key = math.floor(rec.x / D.CELL) * 1000 + math.floor(rec.z / D.CELL)
                local q = cells[key]
                if not q then q = { x = 0, z = 0, n = 0, v = 0, key = key }; cells[key] = q end
                q.x, q.z, q.n = q.x + rec.x, q.z + rec.z, q.n + 1
                q.v = q.v + (c.value or 0) * (c.factory and D.LAB_W or c.builder and D.NANO_W or 1)
            end
        end
        local list = {}
        for _, q in pairs(cells) do q.x, q.z = q.x / q.n, q.z / q.n; list[#list + 1] = q end
        local best, bs
        local movers = Movers(frame)
        local mb = WG and WG.MetalBot
        local fin = mb and mb.finish
        if fin and frame - fin.f <= 90 then                             -- (finish.lua: the place it gives; its own sums below only when that one is too strong)
            local q = fin.For("gators", body.x, body.z)
            local def = q and Known(frame, q.x, q.z, D.DEF_R)
            if q and dfld.Cost(q.x, q.z) and def * k <= ours + Ally(frame, q.x, q.z) then
                P.leadNote = "FINISH"
                return { x = q.x, z = q.z, n = q.n, v = q.v, v0 = q.v, key = q.com and -1 or q.key, com = q.com, def = def }
            end
        end
        local all = 0
        for _, m in ipairs(movers) do all = all + m.need * (C.MICRO.NEED_VALUE or 20) end
        local est = math.max(all, mb and mb.enemyModel and mb.enemyModel.armyEst or 0)
        local lead = (mb and mb.armyGround or 0) >= D.LEAD * est
        local CL = D.COM_LEAD
        local far = CL and (mb and mb.armyGround or 0) >= (CL.K or 3) * math.max(1, est)
        if com and ours >= (far and (CL.MIN or 120) or D.COM) and frame - com.f <= (far and (CL.S or 90) or D.COM_S) * 30 then
            list[#list + 1] = { x = com.x, z = com.z, n = 1, v = D.COM_V, key = -1, com = com.uid }
        end
        table.sort(list, function(p, q) return p.key < q.key end)
        P.leadNote = string.format("army %.0f v %.0f", mb and mb.armyGround or 0, est)
        local him = false                                              -- (COM_LEAD: he can be had now, so the building the dive is at does not hold it)
        if far and P.dive and not P.dive.com and list[1] and list[1].com and dfld.Cost(com.x, com.z) then
            him = (Known(frame, com.x, com.z, D.DEF_R) + Come(movers, com.x, com.z)) * k <= ours + Ally(frame, com.x, com.z)
        end
        if D.HOLD and P.dive and not him then
            for _, q in ipairs(list) do
                if q.key == P.dive.key then
                    local def = Known(frame, q.x, q.z, D.DEF_R) + Come(movers, q.x, q.z)
                    if q.v >= D.HOLD * (P.dive.v0 or P.dive.v) and dfld.Cost(q.x, q.z) and def * D.K * D.STAY <= ours + Ally(frame, q.x, q.z) then
                        q.def, q.v0 = def, P.dive.v0 or P.dive.v
                        return q
                    end
                    break
                end
            end
        end
        for _, q in ipairs(list) do
            local cost = dfld.Cost(q.x, q.z)
            if cost and (lead or cost <= D.NEAR) and (not D.MAXD or q.com or cost <= D.MAXD) then
                local def = Known(frame, q.x, q.z, D.DEF_R) + Come(movers, q.x, q.z)
                local ally = Ally(frame, q.x, q.z)
                if def * (P.dive and P.dive.key == q.key and D.K * D.STAY or k) <= ours + ally then
                    local s = q.v / (cost + 1500) ^ (D.FAR or 1) / (1 + G.DEF_K * def / ours) * (P.dive and P.dive.key == q.key and D.STICKY or 1) * Lean(q.x, q.z)
                    if not bs or s > bs then best, bs, q.def, q.ally = q, s, def, ally end
                end
            end
        end
        return best
    end
    -- MAPS: where the raid map sends the body, in the shape of a dive; old = DiveAt's (their commander and FINISH stay its own)
    local function MapDive(frame, c, old, was)
        if not G.MAPS.SPARE then GMAP.Body(c.list) end
        if old and (old.com or P.leadNote == "FINISH") then return old end
        if G.MAPS.SPARE then return nil end
        local q = GMAP.Place(frame, Lean, com and frame - com.f <= 900 and com or nil)
        if not q then return nil end
        P.leadNote = string.format("MAP: there in %.0f s, open %.0f s", q.eta, q.open)
        return { x = q.x, z = q.z, n = q.n, v = q.got, v0 = q.v, def = 0, key = was and was.pts and Dist(was.x, was.z, q.x, q.z) < 700 and was.key or "map" .. frame, pts = q.pts }
    end
    -- in there: every building round the body, PER units each, the nearest first (nanos before the rest: they reclaim us)
    local function DiveHit(frame, c, at)
        local D, jobs = G.DIVE, {}
        if at.com and Spring.GetUnitPosition(at.com) then local x, _, z = Spring.GetUnitPosition(at.com); jobs[1] = { uid = at.com, x = x, z = z, d = -1e9 } end
        for _, r in ipairs(EI.EcoRecords()) do
            if not r.c.mobile then
                local d = math.min(Dist(r.x, r.z, c.x, c.z), Dist(r.x, r.z, at.x, at.z))
                if d <= D.HIT_R then jobs[#jobs + 1] = { uid = r.uid, x = r.x, z = r.z, d = Dist(r.x, r.z, c.x, c.z) - (r.c.builder and not r.c.factory and 250 or 0) } end
            end
        end
        table.sort(jobs, function(p, q) if p.d ~= q.d then return p.d < q.d end return p.uid < q.uid end)
        local n = math.min(#jobs, math.ceil(#c.list / G.PER))
        if n == 0 then return false end
        local cap = math.ceil(#c.list / n)
        if at.com and jobs[1].uid == at.com then cap = math.max(cap, math.ceil(#c.list / 2)) end
        for i = 1, n do jobs[i].list = {} end
        for _, u in ipairs(c.list) do
            local b, bd
            for i = 1, n do local j = jobs[i]; local d = Dist(u.x, u.z, j.x, j.z) - (at.com == j.uid and 1500 or 0); if #j.list < cap and (not b or d < bd) then b, bd = j, d end end
            b = b or jobs[1]
            b.list[#b.list + 1] = u
        end
        for i = 1, n do
            local j = jobs[i]
            local assign = X.Spread(j.list, X.SafeRing({}, {}, j.x, j.z, j.uid == at.com and 300 or 230 * C.FIRE_FRAC))
            for _, u in ipairs(j.list) do
                local p = assign and assign[u.uid] or j
                X.Move(frame, u.uid, p.x, p.z)
                X.SetTarget(u.uid, Spring.GetUnitPosition(j.uid) and j.uid or nil)
            end
        end
        return true
    end
    -- FREE: a group in front of the body and nothing round it that beats it: it works on the nearest building it can have.  false: drive back to the body
    local function Free(frame, c, body, ours, zones, blasts, hx, hz)
        local F = G.FREE
        if not F or Dist(c.x, c.z, hx, hz) < Dist(body.x, body.z, hx, hz) + F.BACK or Known(frame, c.x, c.z, G.FOE_R) * F.K > ours then return false end
        local near = {}
        for _, r in ipairs(EI.EcoRecords()) do
            local d = X.TargetWeight(r.c, G.WAY) > 0 and Dist(r.x, r.z, c.x, c.z)
            if d and d <= F.R and (not r.c.mobile or #c.list <= (G.CHASE or 1e9) and frame - r.frame <= 90 and not (UnitDefs[r.defID] or {}).canFly) and not (com and Dist(r.x, r.z, com.x, com.z) < G.COM_R) then near[#near + 1] = { r = r, d = d } end
        end
        table.sort(near, function(p, q) if p.d ~= q.d then return p.d < q.d end return p.r.uid < q.r.uid end)
        for i = 1, math.min(6, #near) do
            local r = near[i].r
            if Known(frame, r.x, r.z, G.DEF_R) * F.K <= ours then
                local assign = X.Spread(c.list, X.SafeRing(X.Soft(zones, ours), blasts, r.x, r.z, 230 * C.FIRE_FRAC))
                if assign then
                    for _, u in ipairs(c.list) do
                        local p = assign[u.uid]
                        X.Move(frame, u.uid, p.x, p.z)
                        X.SetTarget(u.uid, Spring.GetUnitPosition(r.uid) and r.uid or nil)
                    end
                    return "free raid"
                end
            end
        end
        for _, u in ipairs(c.list) do X.Move(frame, u.uid, u.x, u.z); X.SetTarget(u.uid, nil) end
        return "free wait"
    end
    -- FINISH (finish.lua): their army is nearly gone, so a group behind or beside the body goes at a place of its own in their base, straight from where it is
    local function Own(frame, c, i, ours)
        local fin = WG and WG.MetalBot and WG.MetalBot.finish
        if not (fin and G.DIVE and dfld and frame - fin.f <= 90 and #c.list >= 3) then return end
        local at = fin.For("gators:" .. i, c.x, c.z)
        if not at or Known(frame, at.x, at.z, G.DIVE.DEF_R) * G.DIVE.K > ours then return end
        if Dist(c.x, c.z, at.x, at.z) <= G.DIVE.REACH and DiveHit(frame, c, at) then return "raid" end
        for _, u in ipairs(c.list) do X.Move(frame, u.uid, at.x, at.z); X.SetTarget(u.uid, nil) end
        return "go"
    end
    -- [PULL] rows: unit-seconds driven toward home by what the group was doing, with nothing of theirs known within 2000 (quiet) and with something (hot)
    local pull, prev, pullF = {}, {}, nil
    local function Pull(frame, all, hx, hz)
        local now = {}
        for _, c in ipairs(all) do
            local quiet
            for _, u in ipairs(c.list) do
                local d, p = Dist(u.x, u.z, hx, hz), prev[u.uid]
                now[u.uid] = { d = d, f = frame, m = c.now }
                if p and p.m and p.d - d > (frame - p.f) then          -- (over an elmo a frame, a third of a Gator's speed)
                    if quiet == nil then quiet = Known(frame, c.x, c.z, 2000) == 0 end
                    local t = pull[p.m] or { 0, 0 }; pull[p.m] = t
                    t[quiet and 1 or 2] = t[quiet and 1 or 2] + (frame - p.f) / 30
                end
            end
        end
        prev = now
        pullF = pullF or frame
        if frame - pullF >= 1800 then
            local s = {}
            for m, t in pairs(pull) do s[#s + 1] = string.format("%s %.0f/%.0f", m, t[1], t[2]) end
            table.sort(s)
            Spring.Echo(string.format("[PULL] %d:%02d unit-seconds toward home, nothing known near / something: %s", math.floor(frame / 1800), math.floor(frame / 30) % 60, #s > 0 and table.concat(s, ", ") or "none"))
            pull, pullF = {}, frame
        end
    end
    local function Row(frame, list, x, z, fx, fz)                      -- side by side at (x, z), facing (fx, fz)
        local dx, dz = fx - x, fz - z
        local d = math.max(1, math.sqrt(dx * dx + dz * dz)); dx, dz = dx / d, dz / d
        table.sort(list, function(p, q) local a, b = -p.x * dz + p.z * dx, -q.x * dz + q.z * dx; if a ~= b then return a < b end return p.uid < q.uid end)
        for i, u in ipairs(list) do
            local rows = math.ceil(#list / G.ROW_N)                    -- (neighbours of the row above each other, so nobody crosses)
            local col, r = math.floor((i - 1) / rows), (i - 1) % rows
            local s = (col - (math.ceil(#list / rows) - 1) / 2) * 60
            X.Move(frame, u.uid, x - dz * s - dx * r * 90, z + dx * s - dz * r * 90)
            X.SetTarget(u.uid, nil)
        end
    end
    -- LEAD_PART (nil = off; 2026-12-24, ln5 10:30-14:00: 119 units "dived" for 3.5 minutes and stood at 6,800-7,600; the next step was 900 on from their MEAN, and the Brutes streaming in from home
    -- kept that in the middle of the map: the front was sent back to it): the step is counted from this part of the group, the furthest on along the way.  Nobody waits for the queue.
    local function Front(c, pts)
        if not (G.LEAD_PART and pts and #c.list >= 8) then return c.x, c.z end
        local l = {}
        for _, u in ipairs(c.list) do
            local bi, bd = 1, nil
            for i, p in ipairs(pts) do local d = (p.x - u.x) ^ 2 + (p.z - u.z) ^ 2; if not bd or d <= bd then bi, bd = i, d end end
            l[#l + 1] = { u = u, i = bi, d = bd }
        end
        table.sort(l, function(p, q) if p.i ~= q.i then return p.i > q.i end if p.d ~= q.d then return p.d < q.d end return p.u.uid < q.u.uid end)
        local n = math.max(4, math.ceil(#l * G.LEAD_PART))
        local x, z = 0, 0
        for i = 1, n do x, z = x + l[i].u.x, z + l[i].u.z end
        return x / n, z / n
    end
    -- DIVE.HUNT: who is near their commander goes for him; the others are given back
    local huntF = -1e9
    local function Hunt(frame, list)
        local H = G.DIVE.HUNT
        local x, _, z = Spring.GetUnitPosition(com.uid)
        local cx, cz = x or com.x, z or com.z
        local near, rest, inR = {}, {}, 0
        for _, u in ipairs(list) do if Dist(u.x, u.z, cx, cz) <= (H.R or 1500) then near[#near + 1] = u else rest[#rest + 1] = u end end
        if #near < (H.N or 8) then return list end
        local vx, _, vz
        if x then vx, _, vz = Spring.GetUnitVelocity(com.uid) end
        local tx, tz = cx + (vx or 0) * 30 * (H.LEAD_S or 1.5), cz + (vz or 0) * 30 * (H.LEAD_S or 1.5)
        for _, u in ipairs(near) do
            local r = ((UnitDefs[u.d] or {}).maxWeaponRange or 230)
            local d = math.max(1, Dist(u.x, u.z, tx, tz))
            local k = math.max(0, d - 0.7 * r) / d                    -- (on its own bearing, 0.7 x its range from him)
            X.Move(frame, u.uid, u.x + (tx - u.x) * k, u.z + (tz - u.z) * k, true)
            X.SetTarget(u.uid, x and com.uid or nil)
            if Dist(u.x, u.z, cx, cz) <= r then inR = inR + 1 end
        end
        -- (lk4w 15:48-16:13: up to 50 units on the place he had left: who stands there and does not see him forgets that sighting)
        if not x then
            local at = 0
            for _, u in ipairs(near) do if Dist(u.x, u.z, cx, cz) <= 400 then at = at + 1 end end
            if at >= 4 then P.comGone = com.f; X.Log(frame, "HUNT: he is not at %.0f,%.0f any more (seen %.0f s ago)", cx, cz, (frame - com.f) / 30) end
        end
        if frame - huntF >= 150 then
            huntF = frame
            local hp, mhp = Spring.GetUnitHealth(com.uid)
            X.Log(frame, "HUNT: %d units on their commander at %.0f,%.0f, %d in range, hp %s", #near, cx, cz, inR, hp and mhp and string.format("%.0f%%", 100 * hp / mhp) or "not seen")
        end
        return rest
    end
    -- away from (ex, ez): to the nearest other cluster that is not on the enemy's side, else toward home
    local function FallBack(frame, c, all, ex, ez, hx, hz)
        local ax, az = c.x - ex, c.z - ez
        local best, bd
        for _, o in ipairs(all) do
            if o ~= c and (o.x - c.x) * ax + (o.z - c.z) * az > 0 then
                local d = Dist(c.x, c.z, o.x, o.z)
                if not bd or d < bd then best, bd = o, d end
            end
        end
        local gx, gz = best and best.x or hx, best and best.z or hz
        local l, e = math.max(1, Dist(c.x, c.z, gx, gz)), math.max(1, math.sqrt(ax * ax + az * az))
        local tx, tz = (gx - c.x) / l + 0.7 * ax / e, (gz - c.z) / l + 0.7 * az / e
        for _, u in ipairs(c.list) do X.Move(frame, u.uid, u.x + tx * 350, u.z + tz * 350); X.SetTarget(u.uid, nil) end
        return best
    end

    -- the scout squads near a fight flank for it; they are its own again when it is over
    local function Lend(frame, body, T)
        for _, sq in ipairs(X.squads) do
            if sq.tour and not sq.find then
                for uid in pairs(sq.units) do
                    local x, _, z = Spring.GetUnitPosition(uid)
                    if x and Dist(x, z, T.x, T.z) <= G.LEND_R then
                        P.lent[uid] = frame
                        body.list[#body.list + 1] = { uid = uid, x = x, z = z, d = Spring.GetUnitDefID(uid) }
                    end
                end
            end
        end
    end
    local function Solo(body)                                           -- one Gator with the scouts
        if solo and Spring.GetUnitDefID(solo) and not Spring.GetUnitIsDead(solo) then return end
        if not G.SOLO or #body.list < G.SOLO then return end
        local u = table.remove(body.list)
        u.sq.units[u.uid] = nil
        local sq = { id = #X.squads + 1, units = { [u.uid] = true }, n = 1, left = {}, lead = u.d, tour = true, solo = true, dir = 1 }
        X.squads[#X.squads + 1] = sq; X.squadOf[u.uid] = sq
        solo = u.uid
    end

    -- the way the body looks: the scouts nearest to it that are not on their first way in, the same ones while they live
    local spot = {}
    local function Spot(frame, c, gx, gz)
        for uid in pairs(spot) do if not Spring.GetUnitDefID(uid) or Spring.GetUnitIsDead(uid) or not X.squadOf[uid] then spot[uid] = nil end end
        local n = 0
        for _ in pairs(spot) do n = n + 1 end
        if n < G.SPOT then
            local pool = {}
            for _, sq in ipairs(X.squads) do
                if sq.tour and not sq.solo and not sq.flood then
                    for uid in pairs(sq.units) do
                        local x, _, z = Spring.GetUnitPosition(uid)
                        if x and not spot[uid] then pool[#pool + 1] = { uid = uid, d = Dist(x, z, c.x, c.z) } end
                    end
                end
            end
            table.sort(pool, function(p, q) if p.d ~= q.d then return p.d < q.d end return p.uid < q.uid end)
            for i = 1, math.max(G.SPOT_ONE and n == 0 and math.min(1, #pool) or 0, math.min(G.SPOT - n, #pool - 2)) do spot[pool[i].uid] = true end          -- (two at least stay on their raids)
        end
        local dx, dz = gx - c.x, gz - c.z
        local d = math.max(1, math.sqrt(dx * dx + dz * dz)); dx, dz = dx / d, dz / d
        local ids = {}
        for uid in pairs(spot) do ids[#ids + 1] = uid end
        table.sort(ids)
        for i, uid in ipairs(ids) do
            if not P.lent[uid] then
                P.lent[uid] = frame
                local s = (i - (#ids + 1) / 2) * G.SPOT_SIDE
                X.Move(frame, uid, c.x + dx * G.SPOT_AHEAD - dz * s, c.z + dz * G.SPOT_AHEAD + dx * s)
                X.SetTarget(uid, nil)
            end
        end
    end

    function P.Main() local b = P.body; if b and b.n >= 5 then return { x = b.x, z = b.z, tx = target and target.x or b.x, tz = target and target.z or b.z } end end
    -- JOIN_STRIKE: at the enemies our Shurikens are on; true when it goes
    local joined = { n = 0, no = 0, logF = 0, ids = {} }
    local function WithStrike(frame, c, need, ours)
        local J, l = C.JOIN_STRIKE, WG and WG.StunStrike
        if not (J and l) then return false end
        local s, sd
        for _, p in ipairs(l) do
            local d = Dist(c.x, c.z, p.x, p.z)
            if frame - p.f <= 15 and p.eta <= J.ETA and d <= J.R and (not sd or d < sd) then s, sd = p, d end
        end
        if not s then return false end
        if ours < need * J.K then joined.no = joined.no + 1; return false end
        local ts = {}
        for id in pairs(s.ids) do
            local x, _, z = Spring.GetUnitPosition(id)
            if x and not Spring.GetUnitIsDead(id) then ts[#ts + 1] = { uid = id, x = x, z = z, st = X.Stunned(id), d = Dist(x, z, c.x, c.z) } end
        end
        if #ts == 0 then return false end
        table.sort(ts, function(p, q) if p.st ~= q.st then return p.st end if p.d ~= q.d then return p.d < q.d end return p.uid < q.uid end)
        local down = 0
        for _, t in ipairs(ts) do if t.st then down = down + 1 end end
        local n = math.max(1, math.min(down > 0 and down or #ts, math.ceil(#c.list / J.PER)))
        local cap = math.ceil(#c.list / n)
        for i = 1, n do ts[i].list = {} end
        for _, u in ipairs(c.list) do
            local b, bd
            for i = 1, n do local t = ts[i]; local d = Dist(u.x, u.z, t.x, t.z); if #t.list < cap and (not bd or d < bd) then b, bd = t, d end end
            b.list[#b.list + 1] = u
        end
        for i = 1, n do
            local t = ts[i]
            if #t.list > 0 then
                local f = { lead = c.lead, target = t.uid, mode = "fight", list = t.list, x = c.x, z = c.z }
                X.FightStep(frame, f, f.list)
                P.fights[#P.fights + 1] = f
            end
        end
        if not joined.ids[s.id] then
            joined.ids[s.id] = true; joined.n = joined.n + 1
            X.Log(frame, "ground JOINS strike %d: %d units worth %.0f at %d of %d enemies (%d stunned), %.0f away, awake there %.0f", s.id, #c.list, ours, n, #ts, down, sd, need)
        end
        return true
    end
    function P.Out(uid) return SO ~= nil and SO.Has(uid) or P.posted ~= nil and P.posted[uid] ~= nil end      -- (on a small team of its own: not the home guard's; game so1n: 9 of 23 teams were taken apart by it within seconds)
    function P.Body() return P.body and P.body.x, P.body and P.body.z, P.body and P.body.n or 0 end

    -- sub-step timing ("epg/<part>" tags) while the profiler is on; the functions themselves otherwise
    local prof = WG and WG.MetalBotProf
    if prof then
        local function Timed(tag, fn)
            return function(...)
                local t0, m0 = prof.Begin()
                local a, b, c = fn(...)
                prof.End("epg/" .. tag, t0, m0)
                return a, b, c
            end
        end
        Clusters, Pick, DiveAt, Free, Beside, Tell = Timed("clusters", Clusters), Timed("pick", Pick), Timed("dive_at", DiveAt), Timed("free", Free), Timed("beside", Beside), Timed("tell", Tell)
        X.Weigh = Timed("weigh", X.Weigh)
        if SO then SO.Step = Timed("split", SO.Step) end
    end
    -- MAPS.LINE: who goes where along the edge; returns the units that are left for the body and the groups behind it
    local posts, postN = {}, 0
    function P.Posts() return posts end
    local function Line(frame, units, hx, hz, zones)
        local L, W = M.LINE, WST.Get(WG)
        local old = posts
        posts, P.posted = {}, {}
        local b, front = P.body, GMAP.FrontAt()
        if not b then for _, o in ipairs(old) do if W.On() then W.Drop("gators:post" .. o.id) end end return units end
        local reach, total = 0.6 * Dist(b.x, b.z, hx, hz), 0
        for _, u in ipairs(units) do u.w = GMAP.W(u.d) * X.HpFrac(u.uid); if Dist(u.x, u.z, hx, hz) >= reach and not (P.partyOf and P.partyOf[u.uid]) then total = total + u.w; u.fore = true end end
        local left = L.SHARE * total
        for _, th in ipairs(GMAP.Threats(frame, hx, hz)) do
            local prev
            for _, o in ipairs(old) do if not o.used and (o.id == th.id or Dist(o.gx, o.gz, th.gx, th.gz) < 500) then prev = o; break end end
            if prev then prev.used = true end
            if th.t > 0 and Dist(th.x, th.z, b.x, b.z) > L.NEAR and not (front and Dist(th.x, th.z, front.x, front.z) <= L.NEAR) then      -- (else it is the main group's own; one that is through is let go: the base's, or the air's)
                local can = {}
                for _, u in ipairs(units) do
                    if u.fore and not P.posted[u.uid] then
                        local d = Dist(u.x, u.z, th.x, th.z)
                        local mine = prev and prev.uids[u.uid]
                        if math.max(0, d - 200) / math.max(20, (UnitDefs[u.d].speed or 60) * 0.85) <= th.t + (mine and L.STAY_S or L.LATE_S) then can[#can + 1] = { u = u, k = d * (mine and 0.4 or 1) } end
                    end
                end
                table.sort(can, function(p, q) if p.k ~= q.k then return p.k < q.k end return p.u.uid < q.u.uid end)
                local p = { id = prev and prev.id or th.id, x = th.x, z = th.z, gx = th.gx, gz = th.gz, t = th.t, list = {}, uids = {}, w = 0, need = th.w, n = th.n }
                for _, e in ipairs(can) do
                    if p.w >= L.K * th.w or left <= 0 then break end
                    p.list[#p.list + 1], p.uids[e.u.uid], P.posted[e.u.uid] = e.u, true, p
                    p.w, left = p.w + e.u.w, left - e.u.w
                end
                if #p.list > 0 then
                    posts[#posts + 1] = p
                    if not prev then postN = postN + 1; X.Log(frame, "LINE %d: %d of ours (%.0f) along the edge to %.0f,%.0f, there before %d of theirs (%.0f) now at %.0f,%.0f, %.0f s", p.id, #p.list, p.w, p.x, p.z, th.n, th.w, th.gx, th.gz, th.t) end
                elseif frame % 150 < C.EVERY then X.Log(frame, "LINE: nobody of the front is at %.0f,%.0f before %d of theirs (%.0f), %.0f s", th.x, th.z, th.n, th.w, th.t) end
            end
        end
        local live = {}
        for _, p in ipairs(posts) do
            live[p.id] = true
            local x, z, v = 0, 0, 0
            for _, u in ipairs(p.list) do x, z, v = x + u.x, z + u.z, v + (UnitDefs[u.d].metalCost or 0) end
            x, z = x / #p.list, z / #p.list
            local foes, need, ours = X.Weigh({ allHalf = true }, p.list, x, z, zones)
            local T
            for _, e in ipairs(foes) do if not e.covered and Dist(e.x, e.z, p.x, p.z) <= L.HOLD_R then T = e; break end end
            if T and ours >= need * G.KEEP then
                local s = { list = p.list, x = x, z = z, lead = p.list[1].d, target = T.uid, mode = "fight" }
                X.FightStep(frame, s, p.list)
                P.fights[#P.fights + 1] = s
                p.now = "fight"
            else
                local px, pz = p.x, p.z
                if T then local d = math.max(1, Dist(T.x, T.z, hx, hz)); px, pz = T.x + (hx - T.x) / d * 650, T.z + (hz - T.z) / d * 650 end      -- (stronger: in front of it, giving ground)
                Row(frame, p.list, px, pz, p.gx, p.gz)
                p.now = "hold"
            end
            if W.On() then W.Post("gators:post" .. p.id, { owner = "gator_group", phase = p.now, x = x, z = z, tx = p.x, tz = p.z, value = v, units = p.uids }, frame) end
        end
        for _, o in ipairs(old) do if not live[o.id] and W.On() then W.Drop("gators:post" .. o.id) end end
        local rest = {}
        for _, u in ipairs(units) do if not P.posted[u.uid] then rest[#rest + 1] = u end end
        return rest
    end
    -- MAPS.SPARE: who raids; returns the units that are left for the edge
    local parties, cand, partyN, sentF, sayS = {}, nil, 0, -1e9, -1e9
    function P.Party(frame, units)
        local S, W = P.SP, WST.Get(WG)
        P.posted = P.posted or {}
        local by, rest, out = {}, {}, {}
        for _, u in ipairs(units) do by[u.uid] = u; u.w = u.w or GMAP.W(u.d) * X.HpFrac(u.uid) end
        local comNow = com and frame - com.f <= 900 and com or nil
        local function Mid(l) local x, z = 0, 0; for _, u in ipairs(l) do x, z = x + u.x / #l, z + u.z / #l end return x, z end
        local function Elsewhere(me)                                          -- (a new raid opens another spot, it does not follow the one that is out)
            return function(x, z)
                local k = Lean(x, z)
                for _, p in ipairs(parties) do if p ~= me and Dist(x, z, p.at.x, p.at.z) < S.APART then k = k * 0.3 end end
                return k
            end
        end
        -- those that are out
        local still = {}
        for _, p in ipairs(parties) do
            local l, why = {}, nil
            for _, u in ipairs(p.list) do if by[u.uid] then l[#l + 1] = by[u.uid] end end
            p.list = l
            if #l < S.LEFT then why = "too few"
            else
                local x, z = Mid(l)
                GMAP.Body(l, p.key)
                local q = GMAP.Place(frame, Elsewhere(p), comNow, p.key)
                if q then p.at, p.ok = q, frame
                else
                    local pw = 0
                    for _, u in ipairs(l) do pw = pw + u.w end
                    if frame - (p.ok or p.f) > S.KEEP_S * 30 then why = "nothing open" elseif GMAP.Near(x, z, 900) > S.KEEP_W * pw then why = "too many near it" end
                    -- SPENT: deep in there with something left to kill it goes on killing: the way back leads through them, and nobody is sent for it
                    if why and S.SPACE and P.body and Dist(x, z, P.body.x, P.body.z) > S.DEEP and G.DIVE then
                        local n, ex, ez = 0, 0, 0
                        for _, r in ipairs(EI.EcoRecords()) do if not r.c.mobile and Dist(r.x, r.z, x, z) <= G.DIVE.HIT_R then n, ex, ez = n + 1, ex + r.x, ez + r.z end end
                        if n > 0 then p.at, why = { x = ex / n, z = ez / n, n = n, eta = 0, open = 0 }, nil; if not p.spent then p.spent = true; X.Log(frame, "PARTY %d is cut off, kills on: %d of %d left", p.id, #l, p.n) end end
                    end
                end
            end
            if why then
                X.Log(frame, "PARTY %d over after %.0f s (%s): %d of %d left", p.id, (frame - p.f) / 30, why, #l, p.n)
                GMAP.Body(nil, p.key)
                if W.On() then W.Drop("gators:" .. p.key) end
            else still[#still + 1] = p; for _, u in ipairs(l) do out[u.uid] = p end end
        end
        parties = still
        for uid, q in pairs(P.posted) do if q.party and not out[uid] then P.posted[uid] = nil end end
        -- who could go next; the raid map is asked for them
        local b, now = P.body, false
        if b and #parties < S.N and frame - sentF >= S.GAP_S * 30 then
            local mine, total = {}, 0
            for _, u in ipairs(units) do if P.inBody[u.uid] and not out[u.uid] then mine[#mine + 1] = u; total = total + u.w end end
            local foe, spare, sp = GMAP.Near(b.x, b.z, S.R), nil, nil
            if S.SPACE then sp = GMAP.Space(out); spare = sp and math.min(sp.spare, S.SHARE * total) or 0
            else spare = math.min(total - S.HOLD * foe, S.SHARE * total) end
            local q
            if spare >= S.MIN then
                local was, have = {}, cand and cand.next
                for _, u in ipairs(cand and cand.list or {}) do was[u.uid] = true end
                local function Key(u) return (was[u.uid] and -400 or 0) - 10 * (UnitDefs[u.d].speed or 0) + (have and Dist(u.x, u.z, have.x, have.z) or 0) end
                table.sort(mine, function(p, r) local a, c = Key(p), Key(r); if a ~= c then return a < c end return p.uid < r.uid end)
                local l, w = {}, 0
                for _, u in ipairs(mine) do if #l >= S.MAX or w + u.w > spare then break end; l[#l + 1], w = u, w + u.w end
                now = true
                GMAP.Body(l, "party")
                q = GMAP.Place(frame, Elsewhere(nil), comNow, "party")
                cand = { list = l, next = q }
                if q and #l >= S.LEFT and GMAP.RaidN("party") == #l then            -- (else the map was made for others: the next one is theirs)
                    partyN = partyN + 1
                    local p = { list = l, w = w, id = partyN, key = "party" .. partyN, f = frame, n = #l, at = q, ok = frame }
                    parties[#parties + 1], cand, sentF, now = p, nil, frame, false
                    GMAP.Body(l, p.key); GMAP.Hand("party", p.key)
                    for _, u in ipairs(l) do out[u.uid] = p end
                    X.Log(frame, "PARTY %d: %d of ours (%.0f of %.0f, theirs at the front %.0f%s) raid %d buildings at %.0f,%.0f, there in %.0f s, open %.0f s; %d out", p.id, p.n, w, total, foe,
                        sp and string.format("; at our ring in %.0f s %.0f v %.0f", sp.T, sp.ours, sp.theirs) or "", q.n, q.x, q.z, q.eta, q.open, #parties)
                end
            end
            if S.SPACE and frame - sayS >= 900 then
                sayS = frame
                X.Log(frame, "RAID? front %.0f v %.0f; at our ring in %.0f s %.0f v %.0f, may leave %.0f; %s", total, foe, sp and sp.T or -1, sp and sp.ours or -1, sp and sp.theirs or -1, spare, spare < S.MIN and "no space" or q and "a place is open" or "nothing open")
            end
        end
        if not now then GMAP.Body(nil, "party") end
        P.partyOf = next(out) and {} or nil
        for _, p in ipairs(parties) do
            local x, z = Mid(p.list)
            local v, at, c = 0, p.at, { list = p.list, x = x, z = z, lead = p.list[1].d }
            for _, u in ipairs(p.list) do v = v + (UnitDefs[u.d].metalCost or 0) end
            if Dist(x, z, at.x, at.z) > G.DIVE.REACH or not DiveHit(frame, c, at) then
                local wx, wz = at.x, at.z
                if at.pts then local ax, az, last = OW.Ahead(at.pts, x, z, 900); if not last then wx, wz = ax, az end end
                Row(frame, c.list, wx, wz, 2 * wx - x, 2 * wz - z)
            end
            local ids = {}
            for _, u in ipairs(p.list) do
                ids[u.uid] = true; P.partyOf[u.uid] = true; P.posted[u.uid] = { party = true }
                local t = P.trace[u.uid] or {}; P.trace[u.uid] = t
                t[#t + 1] = string.format("%.0f,%.0f party", u.x, u.z); if #t > 10 then table.remove(t, 1) end
            end
            if W.On() then W.Post("gators:" .. p.key, { owner = "gator_group", phase = "going", x = x, z = z, tx = at.x, tz = at.z, value = v, units = ids }, frame) end
        end
        for _, u in ipairs(units) do if not out[u.uid] then rest[#rest + 1] = u end end
        return rest
    end
    function P.Step(frame, zones, blasts)
        P.lent, P.fights = {}, {}
        trailOn = {}
        if G.TRAIL and frame - TR.f >= 1800 then
            for id, r in pairs(runs) do if frame - r.f > 300 then runs[id] = nil end end
            TR.f = frame; X.Log(frame, "trail so far: %.0f unit-seconds behind runaways, %.0f let go", TR.ch * C.EVERY / 30, TR.go * C.EVERY / 30)
        end
        local fx, fz = MM.Foe()
        local hx, hz = MM.Base()
        if not (hx and fx) then return end
        if com and com.f <= (P.comGone or -1) then com = nil end
        for _, rec in ipairs(EI.ArmedRecords()) do if rec.c.commander and rec.frame > (P.comGone or -1) then com = { x = rec.x, z = rec.z, f = rec.frame, uid = rec.uid } end end
        local units = Units()
        if GMAP and type(G.MAPS) == "table" and G.MAPS.LINE then units = Line(frame, units, hx, hz, zones) end
        if GMAP and type(G.MAPS) == "table" and G.MAPS.SPARE and G.DIVE then units = P.Party(frame, units) end
        local all = Clusters(units)
        if SO then soH.FallBack, soH.hx, soH.hz = FallBack, hx, hz end
        if #all == 0 then
            P.body, P.inBody = nil, {}
            if SO then SO.Step(frame, all, nil, "gone", true, zones, blasts, P.fights, com) end      -- (the teams that are out go on)
            return
        end
        local body, bv
        for _, c in ipairs(all) do
            local v = c.v * (1 + 0.5 * c.held / #c.list) + 0.0005 * Dist(c.x, c.z, hx, hz)      -- (the one it was, then the one further on)
            if not bv or v > bv then body, bv = c, v end
        end
        Solo(body)
        if SO then
            body.aim = P.dive or target
            soH.worth = P.worth
            SO.Step(frame, all, body, mode0, mode0 == "back" or mode0 == "fight" and (P.needNow or 0) * G.START > (P.worth or 0), zones, blasts, P.fights, com)
        end
        P.inBody = {}
        for _, u in ipairs(body.list) do P.inBody[u.uid] = true end
        P.body = { x = body.x, z = body.z, n = #body.list }
        for _, sq in ipairs(X.squads) do if sq.lead == body.lead and not sq.solo and not sq.play then sq.fx, sq.fz, sq.leadN = body.x, body.z, #body.list end end
        local L = Dist(hx, hz, fx, fz)
        for _, c in ipairs(all) do
            local isBody = c == body
            local foes, need, ours = X.Weigh({ allHalf = true, body = isBody, outrange = c.outrange }, c.list, c.x, c.z, isBody and P.dive and {} or zones)
            local arm = ours
            P.cur = c
            local beside = Beside(frame, c, c.x, c.z)
            if isBody and G.WHOLE_R then
                arm = 0
                for _, u in ipairs(c.list) do if Dist(u.x, u.z, c.x, c.z) <= G.WHOLE_R then arm = arm + u.v end end
                arm = math.max(arm, ours)
            end
            if isBody then
                P.worth = ours
                local was = P.dive
                if GMAP then P.leadNote = nil end
                P.dive = G.DIVE and DiveAt(frame, c, arm) or nil
                if GMAP then P.dive = MapDive(frame, c, P.dive, was) end
                if P.dive and (not was or was.key ~= P.dive.key and frame - (P.diveF or -1e9) >= 150) then
                    P.diveF = frame
                    X.Log(frame, "body DIVES at %.0f,%.0f: %d buildings%s worth %.0f, %.0f known there or near enough to come, ours %.0f of %.0f (%d units), %.0f away, %s, guns there %.0f", P.dive.x, P.dive.z, P.dive.n, P.dive.com and " (their COMMANDER)" or "", P.dive.v, P.dive.def or 0,
                        arm, c.v, #c.list, Dist(c.x, c.z, P.dive.x, P.dive.z), P.leadNote or "", P.dive.ally or 0)
                elseif was and not P.dive then X.Log(frame, "body's dive is over: ours %.0f, %.0f known round it", arm, Known(frame, c.x, c.z, G.DIVE.DEF_R)) end
            end
            if G.DIVE and G.DIVE.HUNT and P.dive and P.dive.com and com then c.list = Hunt(frame, c.list) end
            ours, arm = ours + beside, arm + beside                      -- (WAR; the dive's own sums ask for themselves)
            local dc = Dist(c.x, c.z, hx, hz)
            local struck = #c.list > 0 and WithStrike(frame, c, need, ours)
            if isBody then                                              -- who has run past is the reinforcements'
                local keep = {}
                need = 0
                for _, e in ipairs(foes) do
                    if Dist(e.x, e.z, hx, hz) > dc - G.PAST and not (G.SLOW_R and Slow(e.def) and e.covered and e.d > e.r + 230) then keep[#keep + 1] = e; need = need + X.Need(e.def) * X.HpFrac(e.uid) * (X.Awake and C.JOIN_STRIKE and X.Awake(e.uid) or 1) end      -- (a stunned one counted in full here: the group went back from tanks that could not shoot)
                end
                foes = keep
            end
            if G.TRAIL and #foes > 0 and not struck then
                local on, rest, T = Trail(frame, c, foes, need)
                if on then
                    if #on > 0 then
                        local s = { list = on, x = c.x, z = c.z, lead = c.lead, outrange = c.outrange, target = T.uid, mode = "fight" }
                        X.FightStep(frame, s, on)
                        P.fights[#P.fights + 1] = s
                    end
                    c.list, foes, need = rest, {}, 0
                end
            end
            if isBody and GMAP and type(G.MAPS) == "table" and G.MAPS.LINE and not struck and not P.dive and #foes > 0 and #c.list >= 8 and need * M.LINE.SMALL <= ours then
                local T
                for _, e in ipairs(foes) do if not e.covered then T = e; break end end
                if T then
                    local l, on, rest, v = {}, {}, {}, 0
                    for _, u in ipairs(c.list) do l[#l + 1] = u end
                    table.sort(l, function(p, q) local a, b = Dist(p.x, p.z, T.x, T.z), Dist(q.x, q.z, T.x, T.z); if a ~= b then return a < b end return p.uid < q.uid end)
                    for _, u in ipairs(l) do
                        if v < M.LINE.SMALL_K * need or #on < 2 then on[#on + 1] = u; v = v + (u.v or 0) else rest[#rest + 1] = u end
                    end
                    if #rest > 0 then
                        local sx, sz = 0, 0
                        for _, u in ipairs(on) do sx, sz = sx + u.x / #on, sz + u.z / #on end
                        local s = { list = on, x = sx, z = sz, lead = on[1].d, outrange = c.outrange, target = T.uid, mode = "fight" }
                        X.FightStep(frame, s, on)
                        P.fights[#P.fights + 1] = s
                        smallS = smallS + C.EVERY / 30
                        c.list, foes, need = rest, {}, 0
                    end
                end
            end
            local was = P.was and c.list[1] and P.was[c.list[1].uid]
            local mode
            if AC and isBody and #c.list > 0 then
                local A = G.AIR
                local ag, fig, ax, az = AC.Theirs(EI, frame, c.x, c.z, A.R or 1500, 90)
                local isBare = ag >= (A.N or 3) and ag > AC.KILL * AC.GroupAA(c.x, c.z, 900, Spring.GetMyTeamID())
                    and AC.Figs(c.x, c.z, A.FIG_R or 2500, Spring.GetMyTeamID()) < (A.GO or 1) * (ag + fig) / 2
                if isBare then
                    if not bare.f then bare.f, bare.n0 = frame, #c.list; X.Log(frame, "body BARE: %d Shurikens and %d fighters of theirs over %d units at %.0f,%.0f", ag, fig, #c.list, c.x, c.z) end
                    bare.last = frame
                    bare.s = bare.s + C.EVERY / 30
                elseif bare.f and frame - bare.last > 150 then
                    X.Log(frame, "body bare no more after %.0f s: %d units then, %d now, %.0f s in all", (bare.last - bare.f) / 30, bare.n0, #c.list, bare.s)
                    bare.f = nil
                end
                if A.ACT and isBare and not struck and frame >= (bare.rest or 0) and dc > 0.3 * L then
                    if not bare.act or frame - bare.actL > 150 then bare.act = frame end
                    bare.actL = frame
                    if frame - bare.act > (A.MAX_S or 20) * 30 then bare.rest, bare.act = frame + (A.REST_S or 30) * 30, nil
                    else mode = "back"; FallBack(frame, c, all, ax, az, hx, hz) end
                end
            end
            if mode then                                                    -- (AIR)
            elseif #c.list == 0 then mode = "dive"                              -- (HUNT: all of them are on their commander)
            elseif struck then mode = "strike"
            elseif isBody and P.dive and need * G.DIVE.PASS <= ours then
                local at = P.dive
                mode = "dive"
                local pts = at.pts or dfld and dfld.Way(at.x, at.z)
                local qx, qz = Front(c, pts)
                if Dist(qx, qz, at.x, at.z) > G.DIVE.REACH or not DiveHit(frame, c, at) then
                    local wx, wz = at.x, at.z
                    if pts then local ax, az, last = OW.Ahead(pts, qx, qz, 900); if not last then wx, wz = ax, az end end
                    Row(frame, c.list, wx, wz, 2 * wx - qx, 2 * wz - qz)
                end
                if mode ~= mode0 or frame - sayF >= G.SAY_S * 30 then
                    sayF = frame
                    X.Log(frame, "body dive (%d units worth %.0f, %d groups behind): %d buildings at %.0f,%.0f, theirs known there %.0f, commander %s", #c.list, ours, #all - 1, at.n, at.x, at.z, at.def or 0,
                        com and string.format("%.0f,%.0f", com.x, com.z) or "not seen")
                end
            elseif #foes > 0 then
                local T
                for _, e in ipairs(foes) do if not e.covered then T = e; break end end
                if T and ours >= need * (was == "fight" and G.KEEP or G.START) then
                    mode = "fight"
                    if isBody then Lend(frame, c, T) end
                    c.target, c.mode = T.uid, "fight"
                    X.FightStep(frame, c, c.list)
                    P.fights[#P.fights + 1] = c
                elseif T or need > ours or foes[1].d < 0 or G.KEEP_CLEAR and need * G.START > ours and foes[1].d < foes[1].r + 150 then
                    mode = "back"
                    FallBack(frame, c, all, foes[1].x, foes[1].z, hx, hz)
                end
            end
            if not mode and not isBody then
                mode = Own(frame, c, _, ours) or Free(frame, c, body, ours, zones, blasts, hx, hz)
                if not mode then
                    mode = "join"
                    for _, u in ipairs(c.list) do X.Move(frame, u.uid, body.x, body.z); X.SetTarget(u.uid, nil) end
                end
            elseif not mode then
                for i = #tried, 1, -1 do if frame > tried[i].till then table.remove(tried, i) end end
                local rec, spots = Pick(frame, body, arm, X.Soft(zones, ours), blasts)
                if rec and (not target or target.uid ~= rec.uid) then target = { uid = rec.uid, x = rec.x, z = rec.z, name = (UnitDefs[rec.defID] or {}).name } end
                if not rec then target = nil end
                local gx, gz = target and target.x or fx, target and target.z or fz
                local known = math.max(Known(frame, gx, gz, G.FOE_R), Known(frame, c.x, c.z, G.FOE_R))
                if backing then backing = known * G.GO > arm else backing = known * G.START > arm end
                local mate, md                                          -- (regroup)
                if #c.list < G.FORM and (not SO or need * G.START > ours) and (not G.GROUP_FIGHT or known * G.GO > arm) and Dist(c.x, c.z, gx, gz) < 2500 + 1000 then
                    for _, o in ipairs(all) do
                        local d = o ~= c and Dist(o.x, o.z, c.x, c.z)
                        if d and d <= G.FORM_R and Dist(o.x, o.z, hx, hz) < dc and (not md or d < md) then mate, md = o, d end
                    end
                end
                if mate then
                    mode = "regroup"
                    for _, u in ipairs(c.list) do X.Move(frame, u.uid, mate.x, mate.z); X.SetTarget(u.uid, nil) end
                elseif backing or not target then
                    mode = backing and "hold off" or "go"
                    if backing and target then
                        offF = offF or frame
                        if frame - offF >= G.ELSE_S * 30 then
                            tried[#tried + 1] = { x = target.x, z = target.z, till = frame + G.ELSE_FOR * 30 }
                            X.Log(frame, "body tries elsewhere: %s at %.0f,%.0f is defended (%.0f known, ours %.0f), %d places left alone", target.name or "?", target.x, target.z, known, arm, #tried)
                            offF = nil
                        end
                    end
                    local rg = X.Ring(frame, zones)                     -- (off the edge of their base on the target's side; before anything is known: on the way there)
                    local d = Dist(gx, gz, hx, hz)
                    local k = math.max(G.MID * L, d - (target and G.BACK or 1400 + (rg.R or 0))) / math.max(1, d)
                    local sx, sz = hx + (gx - hx) * k, hz + (gz - hz) * k
                    if GMAP then local px, pz = GMAP.Front(c.x, c.z, gx, gz); if px then sx, sz, mode = px, pz, "front" end end      -- (as far on as is ours)
                    Row(frame, c.list, sx, sz, gx, gz)
                elseif Dist(c.x, c.z, gx, gz) > 900 then
                    mode = "to"
                    local wx, wz = gx, gz
                    local pts = fld and fld.Way(gx, gz)
                    local qx, qz = Front(c, pts)
                    if pts then local ax, az, last = OW.Ahead(pts, qx, qz, 900); if not last then wx, wz = ax, az end end
                    Row(frame, c.list, wx, wz, 2 * wx - qx, 2 * wz - qz)
                else
                    mode = "raid"
                    local jobs = { { uid = target.uid, x = target.x, z = target.z, spots = spots, list = {} } }
                    if #c.list > G.PER then                             -- (a big body: the next targets round this one, PER units each, the nearest units to each)
                        local more = {}
                        for _, r in ipairs(EI.EcoRecords()) do
                            local d = r.uid ~= target.uid and X.TargetWeight(r.c, G.WAY) > 0 and Dist(r.x, r.z, target.x, target.z)
                            if d and d <= G.PER_R and (not r.c.mobile or frame - r.frame <= 90) and not (com and Dist(r.x, r.z, com.x, com.z) < G.COM_R) then more[#more + 1] = { r = r, d = d } end
                        end
                        table.sort(more, function(p, q) if p.d ~= q.d then return p.d < q.d end return p.r.uid < q.r.uid end)
                        for _, m in ipairs(more) do
                            if #jobs >= math.ceil(#c.list / G.PER) then break end
                            local sp = X.SafeRing(X.Soft(zones, ours), blasts, m.r.x, m.r.z, 230 * C.FIRE_FRAC)
                            if #sp > 0 then jobs[#jobs + 1] = { uid = m.r.uid, x = m.r.x, z = m.r.z, spots = sp, list = {} } end
                        end
                    end
                    local cap = math.ceil(#c.list / #jobs)
                    for _, u in ipairs(c.list) do
                        local b, bd
                        for _, j in ipairs(jobs) do local d = Dist(u.x, u.z, j.x, j.z); if #j.list < cap and (not b or d < bd) then b, bd = j, d end end
                        b.list[#b.list + 1] = u
                    end
                    for _, j in ipairs(jobs) do
                        local assign = X.Spread(j.list, j.spots)
                        for _, u in ipairs(j.list) do
                            local p = assign[u.uid]
                            X.Move(frame, u.uid, p.x, p.z)
                            X.SetTarget(u.uid, Spring.GetUnitPosition(j.uid) and j.uid or nil)
                        end
                    end
                end
                if mode ~= mode0 or frame - sayF >= G.SAY_S * 30 then
                    X.Log(frame, "body %s (%d units worth %.0f, %d groups behind): %s at %.0f,%.0f, theirs known there %.0f, commander %s", mode, #c.list, ours, #all - 1,
                        target and target.name or "their base", gx, gz, known, com and string.format("%.0f,%.0f (%.0f off)", com.x, com.z, Dist(com.x, com.z, gx, gz)) or "not seen")
                    sayF = frame
                end
            end
            if isBody and (mode == "fight" or mode == "back") and mode ~= mode0 then
                X.Log(frame, "body %s (%d units worth %.0f, %d groups behind): %d armed in sight worth %.0f at %.0f,%.0f", mode, #c.list, ours, #all - 1, #foes, need, c.x, c.z)
            end
            if isBody then P.mode, P.needNow = mode, need; mode0 = mode; if mode ~= "hold off" and mode ~= "front" then offF = nil end end
            c.now = mode
            if GMAP and isBody then
                local k = mode == "dive" and P.dive and P.dive.pts and "door" or mode
                local fr = mode == "front" and GMAP.FrontAt()
                if fr then gapS, gapN = gapS + Dist(c.x, c.z, fr.x, fr.z), gapN + 1 end
                tally[k] = (tally[k] or 0) + 1
                if frame - tally.f >= 1800 then
                    tally.f = nil
                    local s = {}
                    for m, n in pairs(tally) do s[#s + 1] = string.format("%s %.0f", m, n * C.EVERY / 30) end
                    table.sort(s)
                    X.Log(frame, "MAPS the last minute, seconds: %s%s", table.concat(s, ", "), gapN > 0 and string.format("; %.0f from the edge while in front (now at %.0f,%.0f, the edge %.0f,%.0f); %d shifts so far, %.0f s with part of it on a few", gapS / gapN, c.x, c.z, (GMAP.FrontAt() or c).x, (GMAP.FrontAt() or c).z, postN, smallS) or "")
                    tally, gapS, gapN = { f = frame }, 0, 0
                end
            end
            Tell(frame, c, isBody, _)
            if G.TRACE then
                for _, u in ipairs(c.list) do
                    local t = P.trace[u.uid] or {}; P.trace[u.uid] = t
                    local near, what
                    for _, e in ipairs(foes) do local d = Dist(u.x, u.z, e.x, e.z); if not near or d < near then near, what = d, (UnitDefs[e.def] or {}).name end end
                    t[#t + 1] = string.format("%.0f,%.0f %s%s%s", u.x, u.z, mode, Spring.GetUnitIsStunned and Spring.GetUnitIsStunned(u.uid) and " STUNNED" or "", near and string.format(" %s %.0f", what, near) or "")
                    if #t > 10 then table.remove(t, 1) end
                end
            end
        end
        if G.SPOT and G.SPOT > 0 then Spot(frame, body, target and target.x or fx, target and target.z or fz) end
        Pull(frame, all, hx, hz)
        P.was = {}
        for _, c in ipairs(all) do for _, u in ipairs(c.list) do P.was[u.uid] = c.now end end
    end
    -- between the steps: the fights go on with fresh positions
    function P.Fights(frame)
        for _, c in ipairs(P.fights) do
            for i = #c.list, 1, -1 do
                local u = c.list[i]
                local x, _, z = Spring.GetUnitPosition(u.uid)
                if x then u.x, u.z = x, z else table.remove(c.list, i) end
            end
            if #c.list > 0 then X.FightStep(frame, c, c.list) end
        end
    end
    return P
end
return M
