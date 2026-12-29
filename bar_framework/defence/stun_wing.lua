-- bar_framework/defence/stun_wing.lua  (area_defence's Shurikens as ONE FORCE; defence/air.lua WING = { ... }, off by default)
-- User 2026-12-22: "you need to bring enough to stune everything very quickly ... The bot needs to make enough and save them up then stune the raid
-- ... they can never go in 1 at a time".  Arena study knowledge/learning/studies/2026-12-22_shuriken_stun.md: under the number a raid needs they
-- all die for nothing, over it they lose almost nothing.
--   HOME   Shurikens wait together at the base (saved up) until there are enough for a raid: Need() x SAFE, or x 1 once it is at the eco.
--   FORM   the pack lines up side by side FORM_R from the raid, outside its AA's reach; one that is not in the line is not taken in.
--   IN     the user's rule, shots counted: AA first, then what still moves, then the stunned ones (the one that wakes first); an AA unit with
--          under AA_KEEP seconds of stun left is hit again before that.
--   Under BAIL x what the units still awake need, the rest go home.  Nobody joins a pack that is out (batches of 4
--          sent after a dying pack only died with it, game 20261222_181338).
--
--   local SW = VFS.Include(...).New{ ARMY, UQ, EI, allyID, cfg }
--   SW.Plan(frame, ids, threats, hx, hz)   1 Hz: launches.  threats: area_defence's ({ id, x, z, ids, v, vSeen, dEco, area })
--   SW.Fly(frame)                          every frame (paces itself, FLY_EVERY): the orders of the packs that are out
--   SW.Out(uid) -> bool    SW.Want(threats, incomingN) -> the number to have    SW.Dead(uid)    SW.Stats()
--   ESCORT (user 2026-12-22: "bring one air scout with the shuriken and make and bring fighters ... as soon as you see fighters comming towards the
--   shuriken they should run away ... towards the closest ground aa we have, and have the figs that are with the shuriken fight command towards the
--   enemy figs ... a floor of 1 fig per 4 shuriken"): fighters and one air scout wait and fly with the Shurikens.  An enemy fighter close by or
--   closing: the Shurikens (out or waiting) run to our nearest ground AA, the fighters FIGHT at it.  No pack starts at a raid with fighters over it.
--   A Valiant shoots 680 and does 298/s against a Shuriken's 270: seen 1700 away it needs ~38 s to catch up, seen at 700 it is too late.
--   SW.FigWant(nShurikens) -> fighters to have    SW.Figs() -> fighters we have (finished)
-- Rows: [WING].

local M = {}

M.CFG = {
    SAFE      = 1.25,    -- go with this x the least number that works ...
    URGENT_R  = 700,     -- ... or x 1 when the raid is this close to the eco
    TAKE      = 1.6,     -- at most this x the need on one raid (the rest stay home for the next)
    MIN_PACK  = 4,
    SMALL     = 3,       -- a raid that needs fewer than this is left to the ground units, unless it is within URGENT_R of the eco
    W_LIGHT   = 0.6,     -- Shurikens per unit one shot stuns (Grunt, Pawn)
    W_UNIT    = 0.9,     -- ... per unit that takes more (Blitz, Incisor, Brute)
    W_SHOT    = 0.25,    -- ... at least this per shot it takes (a guess past Brutes, 4 shots: not measured)
    W_AA      = 2,       -- ... per mobile T1 AA unit
    W_AA_T2   = 4,       -- ... per T2 AA unit (flak) and per static AA gun near the raid (a guess: not measured)
    AA_LONG   = false,   -- 2026-12-25 (#270): true = an AA unit counts from its own missile range (a Manticore: 1300, not MOB_R 850), and a group that can only shoot
                         -- aircraft gets no Shurikens (stunned or not, it cannot hurt the ground units)
    STATIC_R  = 900,
    EMP       = 600,     -- one shot (corbw)
    GO_R      = 2000,    -- raids this close to the eco ...
    LEASH     = 2600,    -- ... and a pack turns back past this
    FORM_R    = 1050,    -- the line forms this far from the raid (T1 AA reaches 700-760)
    FORM_TOL  = 170,
    FORM_FRAC = 0.9,
    FORM_S    = 5,       -- a pack waits at most this long for its last ones, then goes without them (or home, if too few are there)
    FAN       = 60,      -- between two Shurikens of the line
    FAN_MAX   = 2200,    -- the line's whole width at most
    FAN_IN    = 620,     -- each keeps its lane until this far from the raid
    SEE       = 400,     -- an ATTACK on a unit not in sight is dropped: MOVE until this close
    ENGAGE_R  = 1000,
    AA_OVER   = 2,
    AA_KEEP   = 2.5,
    BAIL      = 0.5,
    GATHER_R  = 900,     -- only those this close to the waiting place count as here (new ones at the lab, ones on the way back do not)
    SAVE_FRAC = 0.5,     -- with this share of what a bigger raid needs, none are spent on a smaller one
    NEAR_S    = 45,      -- enemies seen this lately within ENGAGE_R of a raid count with it (game 20261222_180935: 4 sent at "1 unit" met 27)
    REST_S    = 6,       -- after a pack turned back, no new one to that place for this long
    EMPTY_S   = 4,       -- nothing left to stun for this long: home
    FLY_EVERY = 3,
    WANT_MAX  = 60,
    ESCORT    = false,   -- fighters, an air scout and running from enemy fighters (header)
    ESC_PER   = 0.25,    -- fighters per Shuriken at least ...
    ESC_VS    = 1.25,    -- ... and this many per enemy fighter seen in the last ESC_SEEN_S (at most one per Shuriken)
    ESC_SEEN_S = 90,
    ESC_TAKE  = false,   -- n (#281, 2026-12-26): the packs' own escort is n x the Shurikens and no more, the rest fly in the one ball (fighter_ball.lua).  Without it nearly every
                         -- fighter was an escort (ESC_VS x those of theirs known): 74 of 96 lost ones.  How many to BUILD stays ESC_PER / ESC_VS
    ESC_R     = 2200,    -- the escort goes at an enemy fighter this close to its Shurikens
    ESC_R_OUT = 900,     -- ... but only this close (over our AA) while the enemy fighters there outnumber the escort (48-62 of them lost a game going out)
    FIG_FIRST = 24,      -- with this many Shurikens (arena: enough for a raid of 3.5k) and too few fighters, only fighters are asked for
    FLEE_NEAR = 1100,    -- the Shurikens run from a fighter this close ...
    FLEE_R    = 1800,    -- ... or this close and coming at them: closing at CLOSING /s or more (a Valiant does 298; at 60 and 2200 they ran from
    CLOSING   = 150,     --     patrols that never came, game 20261222_184344)
    SEND      = false,   -- x the shots that stun the whole raid: so many fly at it if they are there (user 2026-12-25: "1.35x the amount of shuriken needed to stun"); false = TAKE x its need
    RAID_CAP  = false,   -- n (air1, 9:05: "2 units need 30", all 15 waited at home and no strike went out 7:35-10:50): this many + those for its AA answer any raid, counted as for a strike
    ESC_STAND = false,   -- n (#267, 2026-12-25: 13 Shurikens with 3-16 fighters ran from ONE enemy fighter, most of the runs of 5 games): with n of our
                         -- fighters within STAND_R per enemy fighter there they do not run, and they go to a raid with fighters over it
    STAND_R   = 2000,
    SAFE_R    = 450,     -- this close to the AA they run to = there
    CLEAR_S   = 4,       -- no such fighter for this long: over
    BRAVE     = false,   -- { R, GO, STAY } (#274, 2026-12-25, the user's game: 10 Blitzes / Gators killed 41 buildings 7:18-7:36 while 7-10 Shurikens sat 700 away at our AA because of
                         -- 2-3 enemy fighters): a raid within R of the eco is flown at with GO Shurikens per enemy fighter near, whatever the alarm says, and the pack stays with STAY per
    FIG_HOLD_R = 1500,   -- no pack goes to a raid with an enemy fighter this close to it (the escort clears it first if it is ESC_VS x as many)
    SCOUT     = "corfink",
    SCOUT_R   = 850,     -- the scout (and the escort while the raid's AA is awake) stays this far from the raid, on our side: out of T1 AA's reach
    ONE_KEEPER = false,  -- (user 2026-12-24: "only have one shuriken left to stun a unit and the rest can move on ... 16 shurkien stuning 1 unit"): a stunned unit
                         -- keeps one, an awake one gets what it needs + SPARE; the others leave the pack and are free for the next group (false = the spares pile on)
    SPARE     = 1,
    RESERVE   = 0.25,    -- ... and this many more per enemy unit there stay
    WAIT_AA_R = 1500,    -- they wait beside our ground AA nearest the base's centre, if one stands this close to it
    WATCH_EVERY = 15,
    HOLD_OFF  = 1300,    -- at home they keep this far from a raid they are too few for
    -- STRIKE (user 2026-12-22: "use them a little bit offesivly ... stun one enemy group and that gives the ground units enough of an advantage to kill them
    -- easily ... only when there is a decent picture of what is there"; question #87; false = off, true or a table of M.STRIKE's keys): with no raid to
    -- answer, the Shurikens stun a small enemy group that is next to our own ground units, hold it while those kill it, and go home.
    STRIKE    = false,
    -- FOLLOW_UP { T, T_RAID, T_GO, K, ECO_R, MIN_V } (false = off; user 2026-12-25: "going too deep ... there is always a unit behind the first ones all the way to the lab.  There is no point having the
    -- shuriken stun units that are further than the army can reach ... you just always want to bring follow up"; 424 stuns in 4 games: 42% with none of our ground within 7 s, 25% of those died
    -- stunned; 31% with some within 2 s, 81% died; question #267).  A target counts when ground units / guns of ours worth K x it have it in range within T s (strikes), T_RAID s (raids: a stun lets
    -- them catch up), T_GO s when a pack is sent; or it is a raider within ECO_R of our eco.  So the pack stays on the front ones and does not follow the line of units behind them.
    FOLLOW_UP = false,
    SCOUT_MIN = false,   -- n: from this many Shurikens on the labs are asked for an air scout of their own (area_defence), it flies SCOUT_NEAR from the target, beside the pack (user 2026-12-25)
    SCOUT_NEAR = 500,
    AA_NAMES  = { cormist = true, corsent = true, coraak = true, corcrash = true, armsam = true, armyork = true, armaak = true, armjeth = true },
}

M.STRIKE = {
    MIN       = 2,       -- never fewer than this
    SAFE      = 1.25,    -- x the least number that works
    SEEN_S    = 2,       -- a target was in sight this lately ...
    GROUP_R   = 500,     -- ... with the ones this close to it
    PIC_R     = 400,     -- the picture: of 9 points over the group out to this far ...
    PIC       = 0.45,    -- ... this share is in our sight now
    REACH     = 400,     -- only enemies this close to one of our ground units (a Gator shoots 230): what they can kill now, never past them ...
    REACH_IN  = 100,     -- ... and this much further while in
    HOLD      = false,   -- false = hit and run (user: "as hit and run as possible"): home the moment everything there is stunned; true = keep it stunned until dead
    MATE_R    = 600,     -- our ground units this close to it ...
    MATE_K    = 0.3,     -- ... are worth at least this x what it is worth (they do the killing)
    -- (user 2026-12-23: "better target selection they need to be very opertunistic"): every group next to our units is a chance; the best = its worth x how much
    -- the stun changes (all of it up to MATE_EVEN x its worth of ours there, down to SURE of it when they would win anyway) / how long the way is
    MATE_EVEN = 1.5, SURE = 0.3,
    WAY       = 1500,    -- this far away = half as good
    LEAVE_R   = 250,     -- by the time they get there it must still be within REACH + this of our units (2 of 5 strikes on 2026-12-22: "they are gone")
    SPEED     = 270,
    MIN_V     = 50,      -- (metal) a fight worth it: a Grunt; scouts are not counted at all (game 20261222_222727: 14 of 19 strikes at lone Rascals)
    AA_R      = 1200,    -- no AA unit or gun known this close to it
    AA_SEEN_S = 180,
    AA_NEAR   = false,   -- { STAND = 120, MOB_R = 850, MOB_S = 15, BACK = 300, TIGHT = 400, REST_S = 4, CROWD_R = 500, CROWD_S = 8, GROUP_R = 300, HOLD_S = 40, HERE_R = 700 }  (user 2026-12-24, so2n 5:46: "there are shuriken right next to two pounders but they don't stun them ...
                         -- a little bit more agresive ... know the limits a little bit better").  33 strikes before 10:00 in 8 games, 5 hits, 12 turned back for AA; that one for a Thistle 1,100 away that shoots 760.
                         -- A gun counts only to its own range + STAND; a moving AA unit seen within MOB_R in MOB_S costs W_AA Shurikens, it does not stop the strike unless they are too few; no spare one
                         -- wanted for a Pounder; those already together (TIGHT) go in at once; with AA where they wait beside the raid they stand BACK further off instead of going home.
                         -- CROWD: what else counts for how many are needed: this close to the target, seen this lately (was 1,000 and 45 s: 11 wanted for one Pounder, so2n 7:00).  GROUP_R: one target group
                         -- HOLD_S (user, the same message: "they should not be going home ... stun both pounders and let the our units kill them"; sw1: three strikes home after 12 s, 75 and 86% of them stunned,
                         -- one with none as the 12 s went on the way there): in for this long from HERE_R on, and not home when everything is stunned -- the keepers stay while our units are there.
                         -- FIX_W, FIX_W2 (user 2026-12-24: "still a little bit too hesitent ... Shuriken kind of beat ground aa when grouped up"): a standing gun that shoots air costs this many
                         -- Shurikens (T1, T2) instead of stopping every strike.  ENOUGH: this many + those for the AA are enough whatever the group's size, and once in only awake AA (or being alone)
                         -- sends them home (sw2 6:18, 8:18: in and home after 0.0 s, 3 v a few tanks that cannot shoot up)
    COM_R     = 900,     -- nor a commander
    GO_R      = 3500,    -- a strike starts from this far away at most
    BEHIND    = 120,     -- the line forms this far behind our ground units, never nearer the enemy than they are
    FAN       = 45,
    FORM_S    = 20,      -- not in line by then: over
    MAX_S     = 12,      -- in for this long at most
    REST_S    = 8,       -- after one that failed; after a hit AGAIN_S (a stun lasts 7 s)
    AGAIN_S   = 4,
    NO_AA     = false,   -- { [unit name] = true }: these cannot shoot up, they ask for no Shurikens beyond the shots that stun one (user 2026-12-24: "Pounders don't have the same kind of sudo aa that
                         -- light tanks do"; game wr2n, 5:50: 6 there, 9 wanted for two Pounders)
    PREF      = false,   -- { [unit name] = k }: a group with one of these counts k x (user 2026-12-23: Pounders die to Gators only while stunned)
    FOLLOW_F  = 0.5,     -- ... or this share of the free ones if that is more, FOLLOW_MAX at most; no raid out: to our units next to the best group they were too few for
    FOLLOW_MAX = 16,
    FOLLOW    = 4,       -- this many go along with the raid (o.raidAt), FOLLOW_R behind it on our side: from home a target is 40 s away and gone; 0 = none
    FOLLOW_R  = 300,     -- (they see 430, a Gator 330)
}

local floor, ceil, max, min, sqrt = math.floor, math.ceil, math.max, math.min, math.sqrt
local CMD_MOVE, CMD_ATTACK, CMD_FIGHT = 10, 20, 16
local DECLINE, UNSEEN = 40, 150

function M.New(o)
    local C = {}
    for k, v in pairs(M.CFG) do C[k] = v end
    for k, v in pairs(o.cfg or {}) do
        if M.CFG[k] == nil then Spring.Echo("[WING] option '" .. tostring(k) .. "' is not a stun_wing option (typo?)") end
        C[k] = v
    end
    local ARMY, UQ, EI = o.ARMY, o.UQ, o.EI
    local ST = false
    if C.STRIKE then
        ST = {}
        for k, v in pairs(M.STRIKE) do ST[k] = v end
        for k, v in pairs(type(C.STRIKE) == "table" and C.STRIKE or {}) do
            if M.STRIKE[k] == nil then Spring.Echo("[WING] STRIKE option '" .. tostring(k) .. "' is not one (typo?)") end
            ST[k] = v
        end
    end
    local packs, packOf, nextPack = {}, {}, 1
    local stats = { launched = 0, sent = 0, lost = 0, bailed = 0, dissolved = 0, held = 0, by = {} }
    local seen = {}                          -- [enemy] = { till = frame its stun ends, f = last seen }
    local holdLog, flyF = -1e9, -1e9
    local SW = { cfg = C }
    local esc, scout = {}, nil               -- [uid] = pack | false (with the waiting ones)
    local figs, track, watchF = {}, {}, -1e9 -- enemy fighters: { id, x, z, vx, vz, f }
    local ourAA = {}
    local alarm, clearing                    -- the waiting ones' enemy fighter { x, z, f }; a raid the escort clears { x, z, f }
    stats.fled, stats.figHeld, stats.escLost = 0, 0, 0

    local function Clock(f) return string.format("%d:%02d", floor(f / 1800), floor(f / 30) % 60) end
    local function Say(f, fmt, ...) Spring.Echo(string.format("[WING] %s " .. fmt, Clock(f), ...)) end

    -- ── what a unit takes ──────────────────────────────────────────────────────
    local kind = {}
    local function Kind(defID)
        local k = kind[defID]
        if k then return k end
        local d = UnitDefs[defID]
        k = { w = 0, mhp = d and d.health or 1000 }
        if d and UQ.is_mobile(defID) and not d.canFly then
            local armed = d.weapons and #d.weapons > 0
            k.mobile, k.armed = true, armed
            k.aa = (armed and ((UQ.is_dedicated_aa and UQ.is_dedicated_aa(defID)) or C.AA_NAMES[d.name] or UQ.has_aa_weapon and UQ.has_aa_weapon(defID))) and true or false
            local shots = ceil(k.mhp / C.EMP)
            if k.aa and C.AA_LONG then
                k.only = UQ.is_dedicated_aa and UQ.is_dedicated_aa(defID) or false
                k.aaR = 0
                for _, w in ipairs(d.weapons) do
                    local wd = WeaponDefs and WeaponDefs[type(w) == "table" and w.weaponDef or -1]
                    if wd and type(w.onlyTargets) == "table" and w.onlyTargets.vtol then k.aaR = max(k.aaR, wd.range or 0) end
                end
            end
            if k.aa then k.w = ((tonumber((d.customParams or {}).techlevel) or 1) >= 2) and C.W_AA_T2 or C.W_AA
            elseif armed then k.w = shots <= 1 and C.W_LIGHT or max(C.W_UNIT, C.W_SHOT * shots) end
        end
        kind[defID] = k
        return k
    end

    -- (AA_LONG) every unit of it is known and can only shoot aircraft
    local function OnlyAA(t)
        if not C.AA_LONG or #(t.ids or {}) == 0 then return false end
        local recs = EI and EI.Records and EI.Records() or {}
        for _, eid in ipairs(t.ids) do
            local defID = Spring.GetUnitDefID(eid) or (recs[eid] and recs[eid].defID)
            if not (defID and Kind(defID).only) then return false end
        end
        return true
    end

    -- ── enemy fighters, our AA ─────────────────────────────────────────────────
    local figDef, figSpeed = {}, {}
    local function IsFig(defID)
        local v = figDef[defID]
        if v == nil then
            local d = UnitDefs[defID]
            v = d and d.canFly and UQ.is_dedicated_aa and UQ.is_dedicated_aa(defID) and not (UQ.is_bomber and UQ.is_bomber(defID)) and true or false
            figDef[defID] = v
        end
        return v
    end
    local function OwnByDef() return UQ.snapshot and UQ.snapshot(Spring.GetMyTeamID()).byDef or {} end
    local function Watch(frame)
        watchF = frame
        for _, eid in ipairs(UQ.enemies and UQ.enemies(Spring.GetMyTeamID(), o.allyID) or Spring.GetAllUnits()) do
            if Spring.GetUnitAllyTeam(eid) ~= o.allyID then
                local defID = Spring.GetUnitDefID(eid)
                if (not defID or IsFig(defID)) and not (defID and Spring.GetUnitIsBeingBuilt and Spring.GetUnitIsBeingBuilt(eid)) then
                    local x, _, z = Spring.GetUnitPosition(eid)
                    if x then
                        local t = track[eid]
                        local vx, vz = 0, 0
                        if t and frame > t.f and frame - t.f <= 90 then vx, vz = (x - t.x) * 30 / (frame - t.f), (z - t.z) * 30 / (frame - t.f) end
                        local fig = defID ~= nil or (t and t.fig) or false
                        if defID then figSpeed[defID] = UnitDefs[defID].speed or 0
                        else                                           -- a radar dot: a fighter if it flies as fast as a type we have seen
                            local v = sqrt(vx * vx + vz * vz)
                            for _, sp in pairs(figSpeed) do if v >= 0.96 * sp and v <= 1.04 * sp then fig = true end end
                        end
                        track[eid] = { id = eid, x = x, z = z, vx = vx, vz = vz, f = frame, fig = fig }
                    end
                end
            end
        end
        figs = {}
        for eid, t in pairs(track) do if frame - t.f > UNSEEN then track[eid] = nil elseif t.fig then figs[#figs + 1] = t end end
        table.sort(figs, function(a, b) return a.id < b.id end)
    end
    -- the nearest enemy fighter that is a danger to (x, z), and how many are; any = within r whatever it does
    local function Danger(x, z, r, any)
        local n, best, bd = 0, nil, nil
        for _, f in ipairs(figs) do
            local dx, dz = x - f.x, z - f.z
            local d = sqrt(dx * dx + dz * dz)
            if d <= r and (any or d <= C.FLEE_NEAR or (f.vx * dx + f.vz * dz) / max(1, d) >= C.CLOSING) then
                n = n + 1
                if not bd or d < bd then best, bd = f, d end
            end
        end
        return best, n
    end
    -- the enemy fighters round (x, z) are the escort's job: enough of it is near (all = those free to fly out with a new pack, wherever they are)
    local function Stands(x, z, r, all)
        if not C.ESC_STAND then return false end
        local _, n = Danger(x, z, r, true)
        local have = 0
        if all and C.ESC_TAKE then have = SW.Figs()                    -- (the ball too)
        elseif all then
            for uid, at in pairs(esc) do if uid ~= scout and not at then have = have + 1 end end
        else                                 -- any fighter of ours, not only the pack's (fu2: 68 of 73 runs had 1.5 x theirs within 2200, few of them within 1200)
            for defID, uids in pairs(OwnByDef()) do
                if IsFig(defID) then for _, uid in ipairs(uids) do
                    local ex, _, ez = Spring.GetUnitPosition(uid)
                    if ex and (ex - x) ^ 2 + (ez - z) ^ 2 <= C.STAND_R ^ 2 then have = have + 1 end
                end end
            end
        end
        return have >= C.ESC_STAND * n, n
    end
    -- our nearest ground AA to run to: not one the enemy fighter is nearer to than they are; none: home
    local function SafeAA(x, z, foe)
        local best, bd
        for _, a in ipairs(ourAA) do
            local d = (a.x - x) ^ 2 + (a.z - z) ^ 2
            if (not bd or d < bd) and not (foe and (a.x - foe.x) ^ 2 + (a.z - foe.z) ^ 2 < d) then best, bd = a, d end
        end
        if best then return best.x, best.z end
        return SW.homeX or x, SW.homeZ or z
    end
    function SW.Figs()
        local n = 0
        for defID, uids in pairs(OwnByDef()) do
            if IsFig(defID) then for _, uid in ipairs(uids) do if not (Spring.GetUnitIsBeingBuilt and Spring.GetUnitIsBeingBuilt(uid)) then n = n + 1 end end end
        end
        return n
    end
    function SW.FigWant(nS)
        if not C.ESCORT or (nS or 0) <= 0 then return 0 end
        local known, frame = 0, Spring.GetGameFrame()
        for _, r in ipairs(EI and EI.ArmedRecords and EI.ArmedRecords() or {}) do
            if r.defID and IsFig(r.defID) and frame - (r.frame or -1e9) <= C.ESC_SEEN_S * 30 then known = known + 1 end
        end
        return max(ceil(C.ESC_PER * nS), min(nS, ceil(C.ESC_VS * known)))
    end

    -- the least number of Shurikens that stuns this threat
    local AN = ST and ST.AA_NEAR or nil
    local function MobR(k) return max(AN.MOB_R, k.aaR or 0) end
    local function GunR(c) return min(900, ((c.range or 0) > 0 and c.range or 760) + AN.STAND) end
    local function FixW(id)                  -- (AA_NEAR.FIX_W: what a standing gun that shoots air costs, in Shurikens)
        local d = UnitDefs[id or -1]
        return d and (tonumber((d.customParams or {}).techlevel) or 1) >= 2 and AN.FIX_W2 or AN.FIX_W
    end
    function SW.Need(t, skip)                -- (skip: names that count nothing)  -> how many, and how many of them for its AA
        local aaW = 0
        local function W(id)
            local d, k = skip and UnitDefs[id], Kind(id)
            if k.aa then aaW = aaW + k.w end
            return d and skip[d.name] and 0 or k.w
        end
        local recs = EI and EI.Records and EI.Records() or {}
        local frame = Spring.GetGameFrame()
        local w, own = 0, {}
        for _, eid in ipairs(t.ids or {}) do
            local defID = Spring.GetUnitDefID(eid) or (recs[eid] and recs[eid].defID)
            if not defID and EI and EI.GuessType then local g = EI.GuessType(eid); defID = g and g.defID end
            own[eid] = true
            w = w + (defID and W(defID) or C.W_UNIT)              -- (a radar dot of no known type: a tank)
        end
        if t.vSeen and t.vSeen > 0 and t.v > t.vSeen then w = w * min(3, t.v / t.vSeen) end      -- (VALUE_MEMORY_S: part of it is out of sight)
        for _, r in ipairs(EI and EI.ArmedRecords and EI.ArmedRecords() or {}) do
            local c = r.c
            if c and not c.air then
                local d2 = (r.x - t.x) ^ 2 + (r.z - t.z) ^ 2
                if not c.mobile then if c.hitsAir and d2 <= (skip and AN and GunR(c) or C.STATIC_R) ^ 2 then
                        local k = skip and AN and AN.FIX_W and FixW(r.defID) or C.W_AA_T2
                        w, aaW = w + k, aaW + k
                    end
                elseif r.uid and r.defID and not own[r.uid] and d2 <= (skip and AN and (Kind(r.defID).aa and MobR(Kind(r.defID)) or AN.CROWD_R) or C.ENGAGE_R) ^ 2 and frame - (r.frame or -1e9) <= (skip and AN and (Kind(r.defID).aa and AN.MOB_S or AN.CROWD_S) or C.NEAR_S) * 30 then w = w + W(r.defID) end
            end
        end
        return ceil(w - 1e-6), ceil(aaW - 1e-6)
    end

    local function RaidNeed(t)
        if OnlyAA(t) then return 0 end
        if not (C.RAID_CAP and AN) then return (SW.Need(t)) end
        local need, aaW = SW.Need(t, ST.NO_AA or {})
        return min(need, C.RAID_CAP + aaW)
    end

    -- how many Shurikens to have: enough for every raid near us and for what is on its way
    function SW.Want(threats, incomingN)
        local n = 0
        for _, t in ipairs(threats) do if (t.dEco or 1e9) <= 2 * C.GO_R and not OnlyAA(t) then n = n + max(C.MIN_PACK, ceil(C.SAFE * RaidNeed(t))) end end
        n = n + ceil(C.SAFE * C.W_UNIT * (incomingN or 0))
        return min(C.WANT_MAX, n)
    end

    -- ── packs ──────────────────────────────────────────────────────────────────
    local function Drop(uid)
        local p = packOf[uid]
        if not p then return end
        packOf[uid] = nil
        p.u[uid] = nil
        if ARMY.RoleOf(uid) == "DEF_AIR" then ARMY.Release(uid) end
    end
    local rests = {}                         -- places a pack turned back from: { x, z, f }
    local function Rest(p, frame) rests[#rests + 1] = { x = p.x, z = p.z, f = frame } end
    local function Resting(t, frame)
        for i = #rests, 1, -1 do
            local r = rests[i]
            if frame - r.f > C.REST_S * 30 then table.remove(rests, i) elseif (r.x - t.x) ^ 2 + (r.z - t.z) ^ 2 <= C.ENGAGE_R ^ 2 then return true end
        end
        return false
    end
    local function Close(p) for uid in pairs(p.u) do Drop(uid) end; packs[p.id] = nil end
    local function Mine(p)
        local out = {}
        for uid, s in pairs(p.u) do
            local x, _, z = Spring.GetUnitPosition(uid)
            if x and Spring.GetUnitDefID(uid) and ARMY.RoleOf(uid) ~= "RETREAT" then s.uid, s.x, s.z = uid, x, z; out[#out + 1] = s
            else packOf[uid], p.u[uid] = nil, nil end
        end
        table.sort(out, function(a, b) return a.uid < b.uid end)
        return out
    end
    function SW.Out(uid) return packOf[uid] ~= nil end
    -- by = the killer's def (nil: not seen)
    function SW.Dead(uid, by)
        local d = by and UnitDefs[by]
        local k = (packOf[uid] and "" or "home:") .. (d and d.name or "?")
        stats.by[k] = (stats.by[k] or 0) + 1
        if packOf[uid] then stats.lost = stats.lost + 1; packOf[uid].lost = packOf[uid].lost + 1; packOf[uid].u[uid] = nil; packOf[uid] = nil end
    end
    function SW.Stats() return stats, packs end

    -- places in the line, left to right as they stand, so nobody crosses
    local function Line(p, mine)
        local mx, mz = 0, 0
        for _, s in ipairs(mine) do mx, mz = mx + s.x, mz + s.z end
        mx, mz = mx / #mine, mz / #mine
        local dx, dz = mx - p.x, mz - p.z
        local d = sqrt(dx * dx + dz * dz)
        if d < 1 then dx, dz, d = 1, 0, 1 end
        p.ux, p.uz = dx / d, dz / d                                    -- from the raid to us
        table.sort(mine, function(a, b)
            local la, lb = -a.x * p.uz + a.z * p.ux, -b.x * p.uz + b.z * p.ux
            if la ~= lb then return la < lb end
            return a.uid < b.uid
        end)
        if p.strike and p.mx then                                      -- from our ground units, not from wherever the Shurikens come
            local ex, ez = p.mx - p.x, p.mz - p.z
            local e = max(1, sqrt(ex * ex + ez * ez))
            p.ux, p.uz, p.formR = ex / e, ez / e, e + ST.BEHIND
        end
        local gap = min(p.strike and ST.FAN or C.FAN, C.FAN_MAX / max(1, #mine - 1))
        for i, s in ipairs(mine) do s.lane = (i - (#mine + 1) / 2) * gap end
    end

    local function Launch(frame, t, need, home, strike)
        local n = min(#home, max(strike and ST.MIN or C.MIN_PACK, ceil(C.TAKE * need)))
        if C.SEND and not strike then                                  -- (RAID_CAP says how few may go, this how many do)
            local shots, _, aaW = 0, SW.Need(t, ST.NO_AA or {})
            local recs = EI and EI.Records and EI.Records() or {}
            for _, eid in ipairs(t.ids or {}) do
                local d = Spring.GetUnitDefID(eid) or (recs[eid] and recs[eid].defID)
                shots = shots + (d and ceil(Kind(d).mhp / C.EMP) or 2)
            end
            n = min(#home, max(n, ceil(C.SEND * shots) + aaW))
        end
        table.sort(home, function(a, b)
            local da, db = (a.x - t.x) ^ 2 + (a.z - t.z) ^ 2, (b.x - t.x) ^ 2 + (b.z - t.z) ^ 2
            if da ~= db then return da < db end
            return a.uid < b.uid
        end)
        local p = { id = nextPack, tid = t.id, x = t.x, z = t.z, need = need, phase = "form", f0 = frame, u = {}, lost = 0, n0 = n, area = t.area, foeF = frame,
                    strike = strike, minN = strike and ST.MIN or C.MIN_PACK, formR = strike and t.formR or C.FORM_R, tids = strike and t.ids or nil }
        nextPack = nextPack + 1
        p.mx, p.mz, p.ml = t.mx, t.mz, t.ml
        for _ = 1, n do local s = table.remove(home, 1); p.u[s.uid] = { uid = s.uid }; packOf[s.uid] = p end
        packs[p.id] = p
        Line(p, Mine(p))
        local free = {}
        for uid, at in pairs(esc) do if not at then free[#free + 1] = uid end end
        table.sort(free)
        p.nEsc = ceil(#free * n / max(1, n + #home))                   -- (its share of the escort)
        for i = 1, p.nEsc do esc[free[i]] = p end
        stats.launched, stats.sent = stats.launched + 1, stats.sent + n
        if strike then
            stats.strikes = (stats.strikes or 0) + 1
            Say(frame, "STRIKE pack %d: %d go for %d units (%s, needs %d) at %.0f,%.0f, ours there worth %.0f to their %.0f", p.id, n, #t.ids, t.what or "?", need, t.x, t.z, t.mates or 0, t.v or 0)
            return
        end
        Say(frame, "pack %d: %d go for raid #%s (%d units, needs %d) at %.0f,%.0f, %.0f from the eco; %d stay home%s", p.id, n, tostring(t.id), #(t.ids or {}), need,
            t.x, t.z, t.dEco or -1, #home, C.ESCORT and string.format("; %d fighters%s with them", p.nEsc, scout and " and a scout" or "") or "")
    end

    -- 1 Hz: who escorts, which scout, where our AA stands
    local TAKE = { HOME_GUARD = true, AIR_SCREEN = true, MUSTER = true, LINE = true, BLOB = true }
    -- FOLLOW_UP: ours that can kill what is stunned near (x, z), and what of it has (tx, tz) in range within s seconds
    local FU = C.FOLLOW_UP and { T = 2.5, T_RAID = 4, T_GO = 6, K = 0.5, ECO_R = 600, MIN_V = 60, R = 1500 } or nil
    if FU then for k, v in pairs(type(C.FOLLOW_UP) == "table" and C.FOLLOW_UP or {}) do FU[k] = v end end
    local fus = { ok = 0, no = 0, left = 0 }
    local function Killers(x, z)
        local l = {}
        for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, FU.R, SW.team or Spring.GetMyTeamID()) or {}) do
            local defID = Spring.GetUnitDefID(uid)
            local d = defID and UnitDefs[defID]
            if d and not d.canFly and #(d.weapons or {}) > 0 and not (d.customParams or {}).iscommander and not Kind(defID).aa and not C.AA_NAMES[d.name] then
                local v = (d.metalCost or 0) + (d.energyCost or 0) / 70
                local _, _, _, _, b = Spring.GetUnitHealth(uid)
                if v >= FU.MIN_V and (b or 1) >= 1 then
                    local ux, _, uz = Spring.GetUnitPosition(uid)
                    l[#l + 1] = { x = ux, z = uz, v = v, r = 0.95 * (d.maxWeaponRange or 200), sp = d.speed or 0 }
                end
            end
        end
        return l
    end
    local function Followed(l, defID, x, z, s)
        local d = UnitDefs[defID or -1]
        local want, v = FU.K * (d and (d.metalCost or 0) + (d.energyCost or 0) / 70 or 100), 0
        for _, m in ipairs(l) do
            local reach = m.r + m.sp * s
            if (m.x - x) ^ 2 + (m.z - z) ^ 2 <= reach * reach then v = v + m.v; if v >= want then return true end end
        end
        return false
    end
    local function NearEco(area, x, z) return area and area.Dist and area.Dist(x, z) <= FU.ECO_R or false end
    -- a raid or a group: is there anybody to kill what they stun?
    local function AnyFollowed(t, s)
        local l = Killers(t.x, t.z)
        for _, id in ipairs(t.ids or {}) do
            local ex, _, ez = Spring.GetUnitPosition(id)
            if ex and Followed(l, Spring.GetUnitDefID(id), ex, ez, s) then return true end
        end
        return false
    end
    local function Escort(frame, nS)
        local by = OwnByDef()
        ourAA = {}
        local pool, have = {}, 0
        for uid, at in pairs(esc) do
            if not Spring.GetUnitDefID(uid) then esc[uid] = nil; stats.escLost = stats.escLost + 1
            elseif ARMY.RoleOf(uid) ~= "STUN_ESC" and ARMY.RoleOf(uid) ~= nil then esc[uid] = nil          -- (a retreat, a bomber wave's escort)
            else
                have = have + 1
                if at and not packs[at.id] then esc[uid] = false end
            end
        end
        for defID, uids in pairs(by) do
            local d = UnitDefs[defID]
            local fig = IsFig(defID)
            local aa = not fig and d and not d.canFly and ((UQ.is_dedicated_aa and UQ.is_dedicated_aa(defID)) or C.AA_NAMES[d.name])
            if fig or aa then
                for _, uid in ipairs(uids) do
                    local x, _, z = Spring.GetUnitPosition(uid)
                    if x and not (Spring.GetUnitIsBeingBuilt and Spring.GetUnitIsBeingBuilt(uid)) then
                        if aa then ourAA[#ourAA + 1] = { uid = uid, x = x, z = z }
                        elseif esc[uid] == nil then
                            local role = ARMY.RoleOf(uid)
                            if role == nil or TAKE[role] then pool[#pool + 1] = uid end
                        end
                    end
                end
            end
        end
        table.sort(ourAA, function(a, b) return a.uid < b.uid end)
        table.sort(pool)
        local want = SW.FigWant(nS)
        if C.ESC_TAKE then want = min(want, ceil(C.ESC_TAKE * nS)) end
        for i = 1, min(#pool, want - have) do esc[pool[i]] = false; have = have + 1 end
        if have > want + 2 then                                        -- (spare ones go back to the screen)
            local l = {}
            for uid, at in pairs(esc) do if not at then l[#l + 1] = uid end end
            table.sort(l)
            for i = 1, min(#l, have - want) do esc[l[i]] = nil; if ARMY.RoleOf(l[i]) == "STUN_ESC" then ARMY.Release(l[i]) end end
        end
        if scout and (not Spring.GetUnitDefID(scout) or (ARMY.RoleOf(scout) ~= "STUN_ESC" and ARMY.RoleOf(scout) ~= nil)) then scout = nil end
        if not scout and nS >= C.MIN_PACK then
            local sd = UnitDefNames[C.SCOUT]
            local bd
            for _, uid in ipairs(sd and by[sd.id] or {}) do
                local role = ARMY.RoleOf(uid)
                local x, _, z = Spring.GetUnitPosition(uid)
                if x and (role == nil or role == "PICKET" or C.SCOUT_MIN and role == "WAVE" and WG and WG.LabOrders and WG.LabOrders.Origin(uid) == "defence:wing_scout") and not (Spring.GetUnitIsBeingBuilt and Spring.GetUnitIsBeingBuilt(uid)) then
                    local d = (x - (SW.waitX or x)) ^ 2 + (z - (SW.waitZ or z)) ^ 2
                    if not bd or d < bd then scout, bd = uid, d end
                end
            end
            if scout and o.tookScout then o.tookScout(scout) end       -- (the picket line gets another one made)
        end
    end
    -- ── STRIKE (1 Hz) ──────────────────────────────────────────────────────────
    local function Ground(uid)
        local defID = Spring.GetUnitDefID(uid)
        local k = defID and Kind(defID)
        if k and k.mobile and k.armed and not k.aa then local d = UnitDefs[defID]; return (d.metalCost or 0) + (d.energyCost or 0) / 70 end
    end
    -- our ground units near (x, z): what they are worth, their middle, their places
    local function Mates(x, z, r)
        local v, mx, mz, l = 0, 0, 0, {}
        for _, uid in ipairs(Spring.GetUnitsInCylinder(x, z, r, SW.team or Spring.GetMyTeamID()) or {}) do
            local w = Ground(uid)
            if w then
                local ux, _, uz = Spring.GetUnitPosition(uid)
                v, mx, mz, l[#l + 1] = v + w, mx + ux, mz + uz, { x = ux, z = uz }
            end
        end
        if #l == 0 then return 0, nil, nil, l end
        return v, mx / #l, mz / #l, l
    end
    local function Reach(l, x, z, r) for _, m in ipairs(l) do if (m.x - x) ^ 2 + (m.z - z) ^ 2 <= r * r then return true end end return false end
    local function Picture(x, z)
        if not Spring.IsPosInLos then return 1 end
        local n = 0
        for i = 0, 8 do
            local a, r = i * math.pi / 4, i == 0 and 0 or ST.PIC_R
            local px, pz = x + math.cos(a) * r, z + math.sin(a) * r
            if Spring.IsPosInLos(px, Spring.GetGroundHeight and Spring.GetGroundHeight(px, pz) or 0, pz, o.allyID) then n = n + 1 end
        end
        return n / 9
    end
    -- AA or a commander known near (x, z)
    local function Guarded(frame, recs, x, z, have)       -- (AA_NEAR: have = how many Shurikens would be there)
        local mob = 0
        for _, r in ipairs(recs) do
            local c = r.c
            if c and not c.air and r.defID then
                local d2 = (r.x - x) ^ 2 + (r.z - z) ^ 2
                if AN then
                    if not c.mobile and c.hitsAir and d2 <= GunR(c) ^ 2 then
                        if not AN.FIX_W then return "AA" end
                        mob = mob + FixW(r.defID)
                        if mob >= (have or 0) then return "AA" end
                    end
                    if c.mobile and Kind(r.defID).aa and d2 <= MobR(Kind(r.defID)) ^ 2 and frame - (r.frame or -1e9) <= AN.MOB_S * 30 and not (Spring.GetUnitIsStunned and Spring.GetUnitPosition(r.uid) and Spring.GetUnitIsStunned(r.uid)) then
                        mob = mob + Kind(r.defID).w
                        if mob >= (have or 0) then return "AA" end
                    end
                elseif d2 <= ST.AA_R ^ 2 and ((c.mobile and Kind(r.defID).aa and frame - (r.frame or -1e9) <= ST.AA_SEEN_S * 30) or (not c.mobile and c.hitsAir)) then return "AA" end
                if c.commander and d2 <= ST.COM_R ^ 2 and frame - (r.frame or -1e9) <= C.NEAR_S * 30 then return "commander" end
            end
        end
    end
    local short                              -- the group they were least short for in the last minute (the row below)
    local miss                               -- { x, z, v }: our units next to the best group there were too few near for
    local follow = {}                        -- [uid] = { x, z }: goes along with the raid
    SW.follow = follow
    local why = {}                           -- [reason] = times a group was passed over (one row a minute)
    function SW.Strike(frame, ids, busy)
        for uid in pairs(follow) do if packOf[uid] or not Spring.GetUnitDefID(uid) then follow[uid] = nil end end
        if busy then for uid in pairs(follow) do follow[uid] = nil end return end
        SW.team = ids[1] and Spring.GetUnitTeam(ids[1]) or SW.team
        local free, recs = {}, EI and EI.ArmedRecords and EI.ArmedRecords() or {}
        for _, uid in ipairs(ids) do
            if not packOf[uid] and ARMY.RoleOf(uid) ~= "RETREAT" then
                local x, _, z = Spring.GetUnitPosition(uid)
                if x then free[#free + 1] = { uid = uid, x = x, z = z } end
            end
        end
        if #free >= ST.MIN then
            local fresh, used, best = {}, {}, nil
            miss = nil
            for _, r in ipairs(recs) do
                local c = r.c
                if c and c.mobile and not c.air and not c.commander and not c.scout and r.uid and r.defID and frame - (r.frame or -1e9) <= ST.SEEN_S * 30
                   and #(Spring.GetUnitsInCylinder(r.x, r.z, ST.REACH, SW.team or Spring.GetMyTeamID()) or {}) > 0 and Mates(r.x, r.z, ST.REACH) > 0 then fresh[#fresh + 1] = r end
            end
            table.sort(fresh, function(a, b) return a.uid < b.uid end)
            local tried = 0
            for _, r in ipairs(fresh) do
                if not used[r.uid] and tried < 12 then
                    tried = tried + 1
                    local t = { ids = {}, x = 0, z = 0, v = 0, id = "s" .. r.uid }
                    for _, q in ipairs(fresh) do
                        if not used[q.uid] and (q.x - r.x) ^ 2 + (q.z - r.z) ^ 2 <= (AN and AN.GROUP_R or ST.GROUP_R) ^ 2 then
                            used[q.uid] = true
                            t.ids[#t.ids + 1] = q.uid
                            t.x, t.z, t.v = t.x + q.x, t.z + q.z, t.v + (q.c.value or 0)
                        end
                    end
                    t.x, t.z = t.x / #t.ids, t.z / #t.ids
                    if FU then                                          -- (only the ones our ground gets at: the front ones)
                        local l, ids2, x2, z2 = Killers(t.x, t.z), {}, 0, 0
                        for _, id in ipairs(t.ids) do
                            local ex, _, ez = Spring.GetUnitPosition(id)
                            local did = ex and Spring.GetUnitDefID(id)
                            if ex and Followed(l, did, ex, ez, FU.T_GO) then ids2[#ids2 + 1] = id; x2, z2 = x2 + ex, z2 + ez end
                        end
                        t.alone = #ids2 == 0
                        if #ids2 > 0 then t.v = t.v * #ids2 / #t.ids; t.ids, t.x, t.z = ids2, x2 / #ids2, z2 / #ids2 end
                    end
                    t.what = (UnitDefs[r.defID] or {}).name
                    local pool = {}
                    for _, s in ipairs(free) do if (s.x - t.x) ^ 2 + (s.z - t.z) ^ 2 <= ST.GO_R ^ 2 then pool[#pool + 1] = s end end
                    table.sort(pool, function(a, b)
                        local da, db = (a.x - t.x) ^ 2 + (a.z - t.z) ^ 2, (b.x - t.x) ^ 2 + (b.z - t.z) ^ 2
                        if da ~= db then return da < db end
                        return a.uid < b.uid
                    end)
                    local held = false                                  -- (one strike a place)
                    for _, p in pairs(packs) do if (p.x - t.x) ^ 2 + (p.z - t.z) ^ 2 <= C.ENGAGE_R ^ 2 then held = true end end
                    if #pool >= ST.MIN and not held then
                        local no
                        t.mates, t.mx, t.mz, t.ml = Mates(t.x, t.z, ST.MATE_R)
                        if t.alone then no = "no follow-up"
                        elseif t.mates < ST.MATE_K * t.v then no = "no ground units there"
                        elseif t.v < ST.MIN_V then no = "not worth it"
                        elseif OnlyAA(t) then no = "only AA"
                        else
                            local aaW
                            t.need, aaW = SW.Need(t, ST.NO_AA)
                            t.go = max(ST.MIN, ceil(ST.SAFE * t.need))
                            local pref = 1
                            if ST.PREF then                             -- (a Pounder takes 3 shots, and one more in case one is shot down)
                                for _, id in ipairs(t.ids) do
                                    local d = UnitDefs[Spring.GetUnitDefID(id) or -1]
                                    if d and ST.PREF[d.name] then pref = max(pref, ST.PREF[d.name]); t.go = max(t.go, ceil(d.health / C.EMP) + (AN and 0 or 1)) end
                                end
                            end
                            if ST.NO_AA then t.need = max(t.need, ST.PREF and pref > 1 and t.go or 1) end
                            if AN and AN.ENOUGH then                    -- (part of a big group stunned is worth it: only its AA asks for more)
                                local cap = AN.ENOUGH + ceil(ST.SAFE * aaW)
                                t.need, t.go = min(t.need, cap), min(t.go, cap)
                            end
                            local way = pool[min(#pool, t.go)]
                            way = sqrt((way.x - t.x) ^ 2 + (way.z - t.z) ^ 2)
                            local vx, vz, nv = 0, 0, 0
                            for _, id in ipairs(t.ids) do
                                local ex, _, ez = Spring.GetUnitVelocity(id)
                                if ex then vx, vz, nv = vx + ex, vz + ez, nv + 1 end
                            end
                            local s = 30 * (way / ST.SPEED + 2) / max(1, nv)              -- (frames until they are there, the middle of its speeds)
                            t.score = pref * t.v * max(pref > 1 and 1 or ST.SURE, min(1, ST.MATE_EVEN * t.v / max(1, t.mates))) / (1 + way / ST.WAY)
                                * VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(WG).Pull(t.x, t.z, "air")      -- (WAR: where our ground goes in)
                            if #pool < t.go then
                                no = "too few"
                                if not short or t.go - #pool < short.go - short.near then short = { go = t.go, near = #pool, free = #free, v = t.v } end
                                if #free >= t.go and (not miss or t.v > miss.v) then miss = { x = t.mx, z = t.mz, v = t.v } end
                            elseif not Reach(t.ml, t.x + vx * s, t.z + vz * s, ST.REACH + ST.LEAVE_R) then no = "leaving"
                            elseif Resting(t, frame) then no = "resting"
                            else
                                no = Guarded(frame, recs, t.x, t.z, #pool)
                                if not no and C.ESCORT and Danger(t.x, t.z, C.FIG_HOLD_R, true) and not Stands(t.x, t.z, C.FIG_HOLD_R, true) then no = "fighters" end
                                if not no and Picture(t.x, t.z) < ST.PIC then no = "picture" end
                            end
                        end
                        if no then why[no] = (why[no] or 0) + 1
                        elseif not best or t.score > best.score then best = t; best.pool = pool end
                    end
                end
            end
            if best then
                for _, s in ipairs(best.pool) do follow[s.uid] = nil end
                Launch(frame, best, best.need, best.pool, true)
                best.pool = nil
            end
        end
        if frame - (SW.whyF or 0) >= 1800 then
            SW.whyF = frame
            local l = {}
            for k, n in pairs(why) do l[#l + 1] = k .. " " .. n end
            table.sort(l)
            if #l > 0 then Say(frame, "strikes %d so far; groups passed over in the last minute: %s%s", stats.strikes or 0, table.concat(l, ", "),
                short and string.format("; least short: %d wanted, %d within reach, %d free, for %.0f metal", short.go, short.near, short.free, short.v) or "") end
            short = nil
            why = {}
        end
        -- along with the raid
        local rx, rz
        if ST.FOLLOW > 0 and o.raidAt then rx, rz = o.raidAt() end
        if ST.FOLLOW > 0 and not rx and miss then rx, rz = miss.x, miss.z end
        local hx, hz = SW.homeX, SW.homeZ
        if rx and hx then
            local dx, dz = hx - rx, hz - rz
            local d = max(1, sqrt(dx * dx + dz * dz))
            local gx, gz = rx + dx / d * min(d, ST.FOLLOW_R), rz + dz / d * min(d, ST.FOLLOW_R)
            if AN then for k = 1, 4 do
                if not Guarded(frame, recs, gx, gz) then break end
                local b = min(d, ST.FOLLOW_R + k * AN.BACK)
                gx, gz = rx + dx / d * b, rz + dz / d * b
            end end
            if Guarded(frame, recs, gx, gz) or (C.ESCORT and Danger(gx, gz, C.FLEE_R) and not Stands(gx, gz, C.FLEE_R)) then rx = nil
            else
                local n, most = 0, max(ST.FOLLOW, min(ST.FOLLOW_MAX, floor(ST.FOLLOW_F * #free)))
                table.sort(free, function(a, b) return a.uid < b.uid end)
                for _, s in ipairs(free) do
                    if not packOf[s.uid] and n < most and #free >= ST.MIN then
                        n = n + 1
                        follow[s.uid] = { x = gx + (n % 2 == 0 and 40 or -40), z = gz + 50 * floor((n - 1) / 2) }
                    else follow[s.uid] = nil end
                end
            end
        end
        if not rx then for uid in pairs(follow) do follow[uid] = nil end end
        if (next(follow) ~= nil) ~= (SW.following or false) then
            SW.following = next(follow) ~= nil
            Say(frame, SW.following and "Shurikens go along with the raid at %.0f,%.0f" or "the Shurikens leave the raid", rx or 0, rz or 0)
        end
    end

    function SW.FollowStats() return FU and fus or nil end
    function SW.Escorts() local n = 0; for _ in pairs(esc) do n = n + 1 end; return n, scout end

    function SW.Plan(frame, ids, threats, hx, hz)
        SW.homeX, SW.homeZ, SW.threats = hx, hz, threats
        if C.ESCORT then
            Escort(frame, #ids)
            local best, bd
            for _, a in ipairs(hx and ourAA or {}) do
                local d = (a.x - hx) ^ 2 + (a.z - hz) ^ 2
                if d <= C.WAIT_AA_R ^ 2 and (not bd or d < bd) then best, bd = a, d end
            end
            if best then hx, hz = best.x, best.z end
        end
        if alarm and frame - alarm.f > C.CLEAR_S * 30 then alarm = nil end
        clearing = nil
        local home = {}
        for _, uid in ipairs(ids) do
            if not packOf[uid] and ARMY.RoleOf(uid) ~= "RETREAT" then
                local x, _, z = Spring.GetUnitPosition(uid)
                if x and (not SW.waitX or (x - SW.waitX) ^ 2 + (z - SW.waitZ) ^ 2 <= C.GATHER_R ^ 2) then home[#home + 1] = { uid = uid, x = x, z = z } end
            end
        end
        local taken, list = {}, {}
        for _, t in ipairs(threats) do list[#list + 1] = t end
        table.sort(list, function(a, b) if (a.dEco or 0) ~= (b.dEco or 0) then return (a.dEco or 0) < (b.dEco or 0) end return a.id < b.id end)
        for _, p in pairs(packs) do
            for _, t in ipairs(list) do
                -- its raid (or one that came to the same place): no second pack
                if t.id == p.tid then
                    taken[t.id] = p
                    if p.phase == "form" then p.x, p.z, p.need = t.x, t.z, RaidNeed(t) end
                elseif (t.x - p.x) ^ 2 + (t.z - p.z) ^ 2 <= (0.7 * C.ENGAGE_R) ^ 2 then taken[t.id] = taken[t.id] or p end
            end
        end
        local short, cand = nil, {}
        for _, t in ipairs(list) do
            if not taken[t.id] and (t.dEco or 0) <= C.GO_R then
                local need = RaidNeed(t)
                local go = max(C.MIN_PACK, ceil(((t.dEco or 0) <= C.URGENT_R and 1 or C.SAFE) * need))
                if FU and not NearEco(t.area, t.x, t.z) and (t.dEco or 0) > FU.ECO_R and not AnyFollowed(t, FU.T_GO) then fus.left = fus.left + 1      -- (nobody there to kill them)
                elseif need >= C.SMALL or (need > 0 and (t.dEco or 0) <= C.URGENT_R) then
                    cand[#cand + 1] = { t = t, need = need, go = go }
                    if #home < go and (not short or go > short.go) then short = cand[#cand] end
                end
            end
        end
        local saving = short and #home >= C.SAVE_FRAC * short.go
        for _, c in ipairs(cand) do
            local brave = false
            if C.BRAVE and (c.t.dEco or 1e9) <= (C.BRAVE.R or 700) and #home >= c.go then
                local _, a = Danger(c.t.x, c.t.z, C.FLEE_R, true)
                local _, b = Danger(SW.waitX or c.t.x, SW.waitZ or c.t.z, C.FLEE_R, true)
                brave = max(a, b) > 0 and #home >= (C.BRAVE.GO or 3) * max(a, b)
            end
            if not saving and (brave or not alarm) and #home >= c.go and not Resting(c.t, frame) then
                local nFig = 0
                if C.ESCORT then _, nFig = Danger(c.t.x, c.t.z, C.FIG_HOLD_R, true) end
                if brave then
                    Say(frame, "raid #%s is in our eco: %d Shurikens go in spite of the enemy fighters", tostring(c.t.id), #home)
                    Launch(frame, c.t, c.need, home)
                elseif nFig == 0 or Stands(c.t.x, c.t.z, C.FIG_HOLD_R, true) then Launch(frame, c.t, c.need, home)
                else
                    stats.figHeld = stats.figHeld + 1
                    local nE, aa = 0, 0
                    for _, at in pairs(esc) do if not at then nE = nE + 1 end end
                    for _, eid in ipairs(c.t.ids or {}) do local d = Spring.GetUnitDefID(eid); if d and Kind(d).aa then aa = aa + 1 end end
                    if aa == 0 and nE >= C.ESC_VS * nFig then clearing = { x = c.t.x, z = c.t.z } end
                    if frame - (SW.figLogF or -1e9) >= 300 then
                        SW.figLogF = frame
                        Say(frame, "raid #%s has %d fighters over it: the Shurikens wait%s", tostring(c.t.id), nFig, clearing and string.format(", %d fighters clear it", nE) or "")
                    end
                end
            end
        end
        if short and #home > 0 then
            stats.held = stats.held + 1
            if frame - holdLog >= 300 then
                holdLog = frame
                Say(frame, "holding %d at home: raid #%s (%d units) needs %d", #home, tostring(short.t.id), #(short.t.ids or {}), short.go)
            end
        end
        -- where they wait: home, but out of reach of a raid they are too few for
        local wx, wz = SW.waitX or hx, SW.waitZ or hz
        SW.waitX, SW.waitZ = hx, hz
        if short and hx then
            -- back off from where they are, then round the raid, never across it (a raid that has passed the base turns "away from it" to the far side)
            local tx, tz = short.t.x, short.t.z
            local dx, dz = hx - wx, hz - wz
            local k = max(0, min(1, ((tx - wx) * dx + (tz - wz) * dz) / max(1, dx * dx + dz * dz)))
            if (wx + k * dx - tx) ^ 2 + (wz + k * dz - tz) ^ 2 < (C.HOLD_OFF - 1) ^ 2 then
                local a0 = math.atan2(wz - tz, wx - tx)
                if (hx - tx) ^ 2 + (hz - tz) ^ 2 >= C.HOLD_OFF ^ 2 then
                    local turn = (math.atan2(hz - tz, hx - tx) - a0 + math.pi) % (2 * math.pi) - math.pi
                    a0 = a0 + max(-0.2, min(0.2, turn))                -- (about 260 a second, their speed)
                end
                local mx, mz = Game.mapSizeX or 1e9, Game.mapSizeZ or 1e9
                for n = 0, 12 do                                       -- (not pinned against the map's edge)
                    local a = a0 + ceil(n / 2) * (n % 2 == 0 and 1 or -1) * math.pi / 6
                    local x, z = tx + math.cos(a) * C.HOLD_OFF, tz + math.sin(a) * C.HOLD_OFF
                    if x > 200 and z > 200 and x < mx - 200 and z < mz - 200 then SW.waitX, SW.waitZ = x, z; break end
                end
            end
        end
        if alarm and hx then SW.waitX, SW.waitZ = SafeAA(wx, wz, alarm) end
        if ST then
            -- a raid keeps them home only if they are enough for it, those along with the raid included (game 20261222_223044: from 5:30 on 2-3 of them
            -- waited for lone raiders that "need 4" and never went out)
            local nFree, busy = 0, alarm ~= nil
            for _, uid in ipairs(ids) do if not packOf[uid] then nFree = nFree + 1 end end
            for _, c in ipairs(cand) do if nFree >= c.go and not taken[c.t.id] then busy = true end end
            SW.Strike(frame, ids, busy)
        end
        for eid, s in pairs(seen) do if frame - s.f > 900 then seen[eid] = nil end end
    end

    -- ── orders ─────────────────────────────────────────────────────────────────
    -- (interval: a target change goes out at once, not after the broker's 1 s; resend: an ATTACK the engine dropped or finished)
    local function MoveTo(frame, s, x, z)
        s.t = nil
        ARMY.Claim(ARMY.PRIO.RESPOND, s.uid, { role = "DEF_AIR", cmd = CMD_MOVE, x = x, z = z, eps = 60, interval = 9, route = false }, frame)
    end
    local function Hit(frame, p, s, t)
        s.t = t.id
        local d2 = (s.x - t.x) ^ 2 + (s.z - t.z) ^ 2
        if d2 > C.SEE * C.SEE then
            local gx, gz = t.x, t.z
            if s.lane then                                             -- its own lane until FAN_IN
                local along = (s.x - p.x) * p.ux + (s.z - p.z) * p.uz
                if along > C.FAN_IN then
                    local k = C.FAN_IN - 60
                    gx, gz = p.x + p.ux * k - p.uz * s.lane, p.z + p.uz * k + p.ux * s.lane
                else s.lane = nil end
            end
            ARMY.Claim(ARMY.PRIO.RESPOND, s.uid, { role = "DEF_AIR", cmd = CMD_MOVE, x = gx, z = gz, eps = 40, interval = 9, route = false }, frame)
        else
            s.lane = nil
            local idle = (Spring.GetUnitCommandCount and Spring.GetUnitCommandCount(s.uid) or 1) == 0
            ARMY.Claim(ARMY.PRIO.RESPOND, s.uid, { role = "DEF_AIR", cmd = CMD_ATTACK, targetID = t.id, interval = idle and 9 or 3, resend = idle }, frame)
        end
    end

    local function Foes(frame, p)
        local out = {}
        if FU and (not p.kl or frame - p.klF >= 9) then p.kl, p.klF = Killers(p.x, p.z), frame end
        for _, eid in ipairs(Spring.GetUnitsInCylinder(p.x, p.z, C.ENGAGE_R, Spring.ENEMY_UNITS or -4) or {}) do
            local defID = Spring.GetUnitAllyTeam(eid) ~= o.allyID and Spring.GetUnitDefID(eid)
            local k = defID and Kind(defID)
            local x, _, z = Spring.GetUnitPosition(eid)
            local take = k and k.mobile and x and (not p.strike or AN and k.aa or Reach(p.ml or {}, x, z, ST.REACH + ST.REACH_IN))
            if take and FU and not k.aa then
                local sd = seen[eid]
                take = Followed(p.kl, defID, x, z, (p.strike and FU.T or FU.T_RAID) * (sd and sd.st and 1.5 or 1)) or not p.strike and NearEco(p.area, x, z)
                if take then fus.ok = fus.ok + 1 elseif k.armed then fus.no = fus.no + 1 end
            end
            if take then
                local hp, mhp, _, _, build = Spring.GetUnitHealth(eid)
                local emp = hp and select(3, Spring.GetUnitHealth(eid)) or nil
                if not (build and build < 1) then
                    mhp = mhp or k.mhp
                    local s = seen[eid]
                    if emp then                                        -- in sight: its EMP; else what we last saw
                        s = s or {}; seen[eid] = s
                        local st = emp >= mhp or (Spring.GetUnitIsStunned and Spring.GetUnitIsStunned(eid)) or false
                        s.f, s.emp, s.till = frame, emp, st and frame + max(0, (emp / mhp - 1) * DECLINE) * 30 or -1
                        s.st = st and true or false
                    end
                    local st, left = false, 0
                    if s then
                        if emp then st = s.st else st = s.till > frame and frame - s.f <= UNSEEN end
                        left = max(0, (s.till - frame) / 30)
                    end
                    out[#out + 1] = { id = eid, x = x, z = z, k = k, mhp = mhp, emp = emp or 0, st = st, left = left, have = {} }
                end
            end
        end
        return out
    end

    -- the user's rule (arena: combat_arena/stun.lua "wave")
    local function Wave(frame, p, mine, foes)
        local byId, allDown = {}, true
        for _, t in ipairs(foes) do
            byId[t.id] = t
            if not t.st then
                t.need = max(1, ceil((t.mhp - t.emp + 1) / C.EMP))
                t.tier = t.k.aa and 1 or (t.k.armed and 2 or 2.5)
                t.cap = t.k.aa and ceil(t.need * C.AA_OVER) or t.need
                if t.k.armed then allDown = false end
            elseif t.k.aa and t.left < C.AA_KEEP then t.tier, t.need, t.cap = 1, 1, 1
            else t.tier, t.need, t.cap = 3, 1, 1 end
        end
        local free = {}
        for _, s in ipairs(mine) do
            local t = byId[s.t or -1]
            if t and (t.tier < 3 or allDown) and #t.have < t.cap then t.have[#t.have + 1] = s else free[#free + 1] = s end
        end
        local function Take(t, want)
            while #t.have < want and #free > 0 do
                local bi, bd
                for i, s in ipairs(free) do
                    local d = (s.x - t.x) ^ 2 + (s.z - t.z) ^ 2
                    if not bd or d < bd then bi, bd = i, d end
                end
                t.have[#t.have + 1] = table.remove(free, bi)
            end
        end
        local mx, mz = 0, 0
        for _, s in ipairs(mine) do mx, mz = mx + s.x, mz + s.z end
        mx, mz = mx / #mine, mz / #mine
        for _, t in ipairs(foes) do t.d = (t.x - mx) ^ 2 + (t.z - mz) ^ 2 end
        table.sort(foes, function(a, b)
            if a.tier ~= b.tier then return a.tier < b.tier end
            if a.tier == 3 and a.left ~= b.left then return a.left < b.left end
            if a.d ~= b.d then return a.d < b.d end
            return a.id < b.id
        end)
        for _, t in ipairs(foes) do if t.tier == 1 then Take(t, t.need) end end
        for _, t in ipairs(foes) do if t.tier == 1 then Take(t, t.cap) end end
        for _, t in ipairs(foes) do if t.tier == 2 then Take(t, t.need) end end
        for _, t in ipairs(foes) do if t.tier == 2.5 then Take(t, t.need) end end
        if allDown or C.ONE_KEEPER then for _, t in ipairs(foes) do Take(t, 1) end end      -- (ONE_KEEPER: also while some are awake; without it 10 stunned units had no keeper and woke, game chase1n)
        local mv = {}
        for _, t in ipairs(foes) do if t.tier < 3 then mv[#mv + 1] = t end end
        if #mv == 0 then mv = foes end                                 -- everything is held: the spare ones top it up
        local k = 0
        if C.ONE_KEEPER then
            for _, t in ipairs(foes) do if t.tier < 3 then Take(t, t.cap + C.SPARE) end end
            -- (not while its AA is awake: the losses are replaced from the spares)
            for _ = 1, math.min(#free, ceil(C.RESERVE * #foes)) do local t = foes[1]; t.have[#t.have + 1] = table.remove(free) end      -- (a few more, for those shot down)
            if #free > 0 and #foes > 0 and foes[1].tier > 1 then
                for _, s in ipairs(free) do Drop(s.uid) end
                p.alive = (p.alive or #mine) - #free
                stats.movedOn = (stats.movedOn or 0) + #free
                Say(frame, "pack %d: %d stay on %d units (%d stunned), %d move on", p.id, #mine - #free, #foes, (function() local n = 0; for _, t in ipairs(foes) do if t.st then n = n + 1 end end; return n end)(), #free)
                free = {}
            end
        end
        while #free > 0 and #mv > 0 do k = k % #mv + 1; Take(mv[k], #mv[k].have + 1) end
        for _, t in ipairs(foes) do for _, s in ipairs(t.have) do Hit(frame, p, s, t) end end
    end

    local function FlyPack(frame, p)
        local mine = Mine(p)
        p.alive = #mine
        if #mine == 0 then
            if p.lost > 0 then Say(frame, "pack %d is gone: %d lost of %d", p.id, p.lost, p.n0) end
            packs[p.id] = nil
            return
        end
        p.cx, p.cz = 0, 0
        for _, s in ipairs(mine) do p.cx, p.cz = p.cx + s.x / #mine, p.cz + s.z / #mine end
        if C.ESCORT then
            local foe, n = Danger(p.cx, p.cz, C.FLEE_R)
            if foe and Stands(p.cx, p.cz, C.FLEE_R) then
                foe = nil
                if not p.stood then p.stood = true; stats.stood = (stats.stood or 0) + 1; Say(frame, "pack %d stays: %d enemy fighters are for the escort", p.id, n) end
            end
            if foe and C.BRAVE and not p.strike and p.phase ~= "flee" and #mine >= (C.BRAVE.STAY or 2) * n then      -- its raid is still in our eco: it stays on it
                for _, t in ipairs(SW.threats or {}) do if t.id == p.tid and (t.dEco or 1e9) <= (C.BRAVE.R or 700) then foe = nil; break end end
            end
            if foe then
                if p.phase ~= "flee" then
                    p.phase, p.n1, p.runF = "flee", #mine, frame
                    stats.fled = stats.fled + 1
                    p.gx, p.gz = SafeAA(p.cx, p.cz, foe)
                    Say(frame, "pack %d runs: %d enemy fighters, the nearest %.0f away; to our AA at %.0f,%.0f, %d Shurikens and %d fighters", p.id, n,
                        sqrt((foe.x - p.cx) ^ 2 + (foe.z - p.cz) ^ 2), p.gx, p.gz, #mine, p.nEsc or 0)
                end
                p.dangerF, p.foe = frame, foe
            end
            if p.phase == "flee" then
                -- at our AA with no fighter on them: over, they wait there with the others (one pack ran 66 s, 60 of them at the AA)
                local close = foe and Danger(p.cx, p.cz, C.FLEE_NEAR)
                if not close and (p.cx - p.gx) ^ 2 + (p.cz - p.gz) ^ 2 <= C.SAFE_R ^ 2 then
                    Say(frame, "pack %d is at our AA: %d of %d got there in %.0fs", p.id, #mine, p.n1, (frame - p.runF) / 30)
                    return Close(p)
                end
                if frame - p.dangerF > C.CLEAR_S * 30 then
                    Say(frame, "pack %d is clear: %d of %d got away", p.id, #mine, p.n1)
                    Rest(p, frame)
                    return Close(p)
                end
                if frame - (p.goF or -1e9) >= 30 then p.goF = frame; p.gx, p.gz = SafeAA(p.cx, p.cz, p.foe) end
                for i, s in ipairs(mine) do
                    local a, r = i * 2.4, 150 * sqrt(i / #mine)
                    MoveTo(frame, s, p.gx + math.cos(a) * r, p.gz + math.sin(a) * r)
                end
                return
            end
        end
        if p.strike and p.phase ~= "flee" then                         -- where the group is now; gone out of sight, or somebody who shoots air came: home
            local n, x, z = 0, 0, 0
            for _, eid in ipairs(p.tids) do
                local ex, _, ez = Spring.GetUnitPosition(eid)
                if ex then n, x, z = n + 1, x + ex, z + ez end
            end
            local no
            if n > 0 and p.phase == "form" then p.x, p.z, p.foeF = x / n, z / n, frame
            elseif p.phase == "form" and frame - p.foeF > C.EMPTY_S * 30 then no = "they are gone" end
            if frame - (p.chkF or -1e9) >= 15 then
                p.chkF = frame
                no = no or Guarded(frame, EI and EI.ArmedRecords and EI.ArmedRecords() or {}, p.x, p.z, #mine)
                local v, mx, mz, l = Mates(p.x, p.z, ST.MATE_R + 150)
                if v > 0 then
                    p.mateF, p.ml = frame, l
                    if p.phase == "form" then p.mx, p.mz = mx, mz; Line(p, mine) end
                end
                p.mateF = p.mateF or frame
                if frame - p.mateF > 60 then no = no or "nobody there to kill them" end
            end
            if AN and p.phase == "in" and not p.hereF then
                if (p.cx - p.x) ^ 2 + (p.cz - p.z) ^ 2 <= AN.HERE_R ^ 2 or frame - p.inF > 25 * 30 then p.hereF, p.inF = frame, frame end
            elseif p.phase == "in" and frame - p.inF > (AN and AN.HOLD_S or ST.MAX_S) * 30 then no = no or "long enough" end
            if no then
                Say(frame, "STRIKE pack %d home (%s): %d of %d back, held %.0f%% at best", p.id, no, #mine, p.n0, 100 * (p.best or 0))
                rests[#rests + 1] = { x = p.x, z = p.z, f = frame + ((AN and AN.REST_S or ST.REST_S) - C.REST_S) * 30 }
                return Close(p)
            end
        end
        if p.phase == "form" then
            local there, near = 0, {}
            for _, s in ipairs(mine) do
                s.lane = s.lane or 0
                local gx = p.x + p.ux * p.formR - p.uz * s.lane
                local gz = p.z + p.uz * p.formR + p.ux * s.lane
                gx = max(100, min((Game.mapSizeX or 1e9) - 100, gx)); gz = max(100, min((Game.mapSizeZ or 1e9) - 100, gz))
                local d = sqrt((s.x - gx) ^ 2 + (s.z - gz) ^ 2)
                if d <= C.FORM_TOL then there = there + 1 end
                if d <= 3 * C.FORM_TOL then near[s.uid] = true end
                MoveTo(frame, s, gx, gz)
            end
            if AN and p.strike then                                    -- (together already: in, the others come after)
                local k = 0
                for _, s in ipairs(mine) do if (s.x - p.cx) ^ 2 + (s.z - p.cz) ^ 2 <= AN.TIGHT ^ 2 then k = k + 1 end end
                if k >= max(p.minN, min(p.need, #mine)) and k >= 0.6 * #mine then
                    p.phase, p.inF, p.foeF = "in", frame, frame
                    Say(frame, "pack %d goes in: %d together, no line, after %.1fs", p.id, k, (frame - p.f0) / 30)
                    return
                end
            end
            if there >= 0.5 * #mine then p.halfF = p.halfF or frame end
            local late = p.halfF and frame - p.halfF >= C.FORM_S * 30
            if there >= C.FORM_FRAC * #mine or late then
                for _, s in ipairs(mine) do if not near[s.uid] then Drop(s.uid); p.alive = p.alive - 1 end end
                if p.alive < max(p.minN, p.need) then
                    stats.dissolved = stats.dissolved + 1
                    Say(frame, "pack %d: only %d of %d in the line, needs %d: home", p.id, p.alive, p.n0, p.need)
                    Rest(p, frame)
                    return Close(p)
                end
                p.phase, p.inF, p.foeF = "in", frame, frame
                Say(frame, "pack %d goes in: %d side by side after %.1fs", p.id, p.alive, (frame - p.f0) / 30)
            elseif frame - p.f0 > (p.strike and ST.FORM_S or 40) * 30 then
                stats.dissolved = stats.dissolved + 1
                Say(frame, "pack %d never formed: home", p.id)
                Rest(p, frame)
                return Close(p)
            end
            return
        end
        local foes = Foes(frame, p)
        p.foeIds = {}
        for _, t in ipairs(foes) do if t.k.armed then p.foeIds[t.id] = true end end
        local nArmed, sx, sz, awake, aa, down, aaW = 0, 0, 0, 0, 0, 0, 0
        for _, t in ipairs(foes) do
            if t.k.armed then
                nArmed, sx, sz = nArmed + 1, sx + t.x, sz + t.z
                if t.st then down = down + 1 else awake = awake + t.k.w; if t.k.aa then aa, aaW = aa + 1, aaW + t.k.w end end
            end
        end
        p.aaAwake = aa
        if nArmed > 0 then
            p.foeF = frame
            p.x, p.z = sx / nArmed, sz / nArmed
            local frac = down / nArmed
            if frac > (p.best or 0) then p.best, p.bestF = frac, frame end
        end
        if p.strike and AN and nArmed > 0 and down == nArmed and not p.hitF then
            p.hitF = frame
            Say(frame, "STRIKE pack %d hit: %d units stunned after %.1fs, %d of %d stay on them", p.id, down, (frame - p.inF) / 30, #mine, p.n0)
            stats.hits = (stats.hits or 0) + 1
        end
        if p.strike and not (ST.HOLD or AN) and nArmed > 0 and down == nArmed then
            Say(frame, "STRIKE pack %d hit: %d units stunned after %.1fs, %d of %d go back", p.id, down, (frame - p.inF) / 30, #mine, p.n0)
            stats.hits = (stats.hits or 0) + 1
            rests[#rests + 1] = { x = p.x, z = p.z, f = frame + (ST.AGAIN_S - C.REST_S) * 30 }
            return Close(p)
        end
        local why
        if frame - p.foeF >= C.EMPTY_S * 30 then why = "nothing left there"
        elseif p.area and p.area.Dist and p.area.Dist(p.x, p.z) > C.LEASH then why = "it left"
        elseif #mine < (p.strike and 1 or C.BAIL) * ((p.strike and AN and AN.ENOUGH or C.RAID_CAP) and max(aaW, nArmed > down and 2 or 0) or awake) then why = "too few left"; stats.bailed = stats.bailed + 1; Rest(p, frame) end
        if why then
            Say(frame, "pack %d home (%s): %d of %d back, held %.0f%% at best (%.1fs after going in)", p.id, why, #mine, p.n0, 100 * (p.best or 0), ((p.bestF or p.inF) - p.inF) / 30)
            return Close(p)
        end
        if #foes > 0 then Wave(frame, p, mine, foes)
        else for _, s in ipairs(mine) do MoveTo(frame, s, p.x, p.z) end end
    end

    -- the escort and the scout, after each watch
    local function FlyEscort(frame)
        local lead
        for _, p in pairs(packs) do if p.cx and (not lead or p.id < lead.id) then lead = p end end
        local function Side(p)                                         -- our side of the raid, out of its AA's reach
            return p.x + (p.ux or 0) * C.SCOUT_R, p.z + (p.uz or 0) * C.SCOUT_R
        end
        local l = {}
        local count, foeOf = {}, {}                                    -- (per pack, 0 = the waiting ones)
        for uid, at in pairs(esc) do
            l[#l + 1] = uid
            local key = at and packs[at.id] and at.id or 0
            count[key] = (count[key] or 0) + 1
        end
        table.sort(l)
        for i, uid in ipairs(l) do
            local p = esc[uid] and packs[esc[uid].id] or nil
            local cx, cz = SW.waitX, SW.waitZ
            if p and p.cx then cx, cz = p.cx, p.cz end
            if cx then
                local key = p and p.id or 0
                if foeOf[key] == nil then
                    local foe, n = Danger(cx, cz, C.ESC_R, true)
                    if foe and n > (count[key] or 0) then foe = Danger(cx, cz, C.ESC_R_OUT, true) end
                    foeOf[key] = foe or false
                end
                local foe = foeOf[key]
                local x, z
                if foe then x, z = foe.x, foe.z
                elseif p and p.cx and p.phase == "in" and (p.aaAwake or 0) == 0 then x, z = p.x, p.z
                elseif p and p.cx and p.phase ~= "flee" then x, z = Side(p)
                elseif not p and clearing then x, z = clearing.x, clearing.z
                else x, z = cx, cz end
                local a = i * 2.4
                ARMY.Claim(ARMY.PRIO.RESPOND, uid, { role = "STUN_ESC", cmd = CMD_FIGHT, x = x + math.cos(a) * 90, z = z + math.sin(a) * 90, eps = 150, interval = 15, route = false }, frame)
            end
        end
        if scout and Spring.GetUnitDefID(scout) then
            local x, z = SW.waitX, SW.waitZ
            if lead then
                if lead.phase == "flee" then x, z = lead.gx, lead.gz
                elseif C.SCOUT_MIN and lead.phase == "in" then x, z = lead.x + (lead.ux or 0) * C.SCOUT_NEAR, lead.z + (lead.uz or 0) * C.SCOUT_NEAR      -- (near enough to see the AA behind them)
                else x, z = Side(lead) end
            elseif C.SCOUT_MIN then                                    -- no pack out: with those that go along with the raid
                local n, fx, fz = 0, 0, 0
                for _, g in pairs(SW.follow or {}) do n, fx, fz = n + 1, fx + g.x, fz + g.z end
                if n > 0 then x, z = fx / n, fz / n end
            end
            if x then ARMY.Claim(ARMY.PRIO.RESPOND, scout, { role = "STUN_ESC", cmd = CMD_MOVE, x = x, z = z, eps = 150, interval = 15, route = false }, frame) end
        end
    end

    local ST_SPEED = ST and ST.SPEED or 270
    function SW.Fly(frame)
        local watched = false
        if C.ESCORT and SW.waitX and frame - watchF >= C.WATCH_EVERY then
            Watch(frame)
            watched = true
            local foe, n = Danger(SW.waitX, SW.waitZ, C.FLEE_R)
            if foe then
                if not alarm and frame - (SW.alarmLogF or -1e9) >= 300 then
                    SW.alarmLogF = frame
                    Say(frame, "%d enemy fighters come at the waiting Shurikens: they go to our AA (%d stand)", n, #ourAA)
                end
                alarm = { x = foe.x, z = foe.z, f = frame }
            end
        end
        if next(packs) == nil or frame - flyF < C.FLY_EVERY then
            if watched then FlyEscort(frame) end
            if next(packs) == nil and WG then WG.StunStrike = nil end
            return
        end
        flyF = frame
        local l = {}
        for _, p in pairs(packs) do l[#l + 1] = p end
        table.sort(l, function(a, b) return a.id < b.id end)
        for _, p in ipairs(l) do FlyPack(frame, p) end
        -- WG.StunStrike: who is being stunned, for the ground units (early_pair JOIN_STRIKE): { { x, z, eta = s until they are there, ids = { [enemy] = true }, n, f } }
        local out = {}
        for _, p in ipairs(l) do
            if packs[p.id] and p.phase == "in" and p.cx then
                out[#out + 1] = { id = p.id, x = p.x, z = p.z, eta = max(0, sqrt((p.cx - p.x) ^ 2 + (p.cz - p.z) ^ 2) - 150) / ST_SPEED, ids = p.foeIds or {}, n = p.alive or 0, f = frame }
            end
        end
        if WG then WG.StunStrike = #out > 0 and out or nil end
        local W = VFS.Include("LuaUI/Widgets/bar_framework/war_state.lua").Get(WG)                       -- WAR: the packs that go in, for the bombers, the Banishers and the raid groups
        if W.On() then
            for _, p in ipairs(l) do
                if packs[p.id] and p.cx and p.x then
                    local units, v = {}, 0
                    for uid in pairs(p.u) do units[uid] = true; local d = UnitDefs[Spring.GetUnitDefID(uid) or -1]; if d then v = v + (d.metalCost or 0) + (d.energyCost or 0) / 70 end end
                    W.Post("shurikens:" .. p.id, { owner = "stun_wing", domain = "air", strike = true, phase = p.phase == "in" and "fight" or p.phase == "flee" and "back" or "go", x = p.cx, z = p.cz, tx = p.x, tz = p.z,
                        value = v, speed = ST_SPEED, units = units }, frame)
                end
            end
        end
        if watched then FlyEscort(frame) end
    end

    return SW
end

return M
