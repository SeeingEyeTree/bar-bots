-- combat_arena/field.lua -- the RECLAIM-FIELD contest (arena kind "field"; injected into referee.lua by combat_arena.py, so it sees the
-- referee's locals: Give, UnitsIn, FeaturesIn, Info, DynConcave, FocusSticky, Leash, EndFight, ...).
-- (2026-12-17, user: "The question is how to win a reclaim field.  Give both sides ~100 m/s and all the energy needed and spine grids to spend,
-- and a starting 10 brutes of starting metal ... when to add rez bots, when to add brutes, when to add pounders, if and when to add spam ...
-- how to reinforce based on state and how to control the units.  Diving to try and kill or force enemy rez bots off the field might be worth".)
-- Study: knowledge/learning/studies/2026-12-17_winning_a_reclaim_field.md.
--
-- One contest per cell for sc.field_s seconds:
--   ECONOMY  each side banks sc.income metal/s; energy is free; build power unlimited (sc.spend > 0: the labs spend at most that many
--            metal/s, the rest stays banked); a unit bought appears at the side's LAB (sc.lab elmos
--            from the centre, on its own side) and walks in.  Metal its rez bots RECLAIM goes into its bank; units they RESURRECT join it.
--   START    the policy's `start` comp, 700 from the centre.
--   POLICY   (sc.pol.a / sc.pol.b; parsed by combat_arena.py from "k=v,..." strings):
--     start        {name = n}                      the starting units
--     rez_min      rez bots always kept (0)
--     rez_per      one more rez bot per this much of OUR wreck metal (wrecks whose nearest armed unit is ours); 0 = off
--     rez_pad      rez bots work only wrecks out of every armed foe's own range + rez_pad (0; < 0 = inside their reach), and step back
--                  inside range + rez_pad - 40
--     rez_max      cap (20)
--     rez_mode     "res" resurrect / "rec" reclaim / "mix" (resurrect wrecks of units worth >= 200 metal, reclaim the rest)
--     rez_repair   1 = an idle rez bot repairs a damaged friend (< 60% hp, out of contact) within 450
--     pound        value share of the army in Pounders (cormart), bought while below it
--     pound_rez    1 = Pounders target enemy rez bots in range first
--     spam, spam_share   a spam unit name and its value share
--     hunt         1 = spam units go for the nearest enemy rez bot (SET_TARGET + MOVE); without a rez bot to hunt they fight as spam
--     army         the dynamic-concave cfg for the main line (gap, focus, ...; spam = 1 is set when the policy has spam)
--   CONTROL  main line: DynConcave vs the foe's armed units (when they have none: FIGHT at their nearest unit); sticky focus (rez bots are the
--            weakest targets in reach, so the line kills rez bots it can reach); Pounders stand 0.85 x range behind the front from the nearest
--            foe; rez bots work the nearest SAFE wreck (at most 2 per wreck), step 300 toward the lab when inside an armed foe's range + 100.
--   ROWS     the fight row gets row.field = { a = SIDE, b = SIDE, tl = timeline, wreck_left, ... }, SIDE = { score (alive metal + bank), bank,
--            army (alive metal), alive {name: n}, bought, bought_by, reclaimed, rezzed, rezzed_n, rez_hp0 (mean hp share of a raised unit when
--            it appeared), rez_built, rez_lost, field_share }; timeline every 15 s: t, a / b = { bank, army, rez, rec, res, near }, wm, wa, wb.
local F = {}
local SAFE_PAD, STEP_BACK = 0, 300   -- timeline: wreck metal out of every armed foe's own range + SAFE_PAD
local REZ_NAME, POUND_NAME, BRUTE_NAME = "cornecro", "cormart", "corraid"
local CMD_RES = (CMD and CMD.RESURRECT) or 125
local function MCost(def) local d = UnitDefs[def]; return d and (d.metalCost or 0) or 0 end
local function D2(ax, az, bx, bz) return (ax - bx) ^ 2 + (az - bz) ^ 2 end

function F.Spawn(c, sc)
    local dir = sc.west and 1 or -1          -- a is west (x smaller) when dir = 1
    local L = sc.lab or 1600
    local S = { lab = { a = { c.cx - dir * L, c.cz }, b = { c.cx + dir * L, c.cz } }, dir = dir,
                bank = { a = 0, b = 0 }, pend = { a = {}, b = {} }, known = {}, born = {},
                W = {}, claim = {}, job = {}, tl = {}, gone = { reclaim_tail = 0, destroyed = 0 },
                st = {}, pol = sc.pol or {} }
    for _, side in ipairs({ "a", "b" }) do
        S.st[side] = { bought = 0, bought_by = {}, reclaimed = 0, rezzed = 0, rezzed_n = 0, rez_hp0 = 0, rez_built = 0, rez_lost = 0 }
        S.pol[side] = S.pol[side] or {}
        local p = S.pol[side]
        p.army = p.army or { gap = 50, focus = 1 }
        if p.spam then p.army.spam = 1; p.army.pat = p.army.pat or 1; p.army.gaps = p.army.gaps or 0.6; p.army.interval = p.army.interval or 1 end
    end
    for side, team in pairs({ a = 0, b = 1 }) do
        local sx = c.cx + (side == "a" and -dir or dir) * 700
        local names = {}
        for name in pairs(S.pol[side].start or { [BRUTE_NAME] = 10 }) do names[#names + 1] = name end
        table.sort(names)
        for i, name in ipairs(names) do
            if not UnitDefNames[name] then Row({ kind = "skip", id = sc.id, why = "unknown unit " .. name }); return false end
            Give(name, (S.pol[side].start or { [BRUTE_NAME] = 10 })[name], team, sx, c.cz + (i - (#names + 1) / 2) * 300)
        end
    end
    c.sc, c.comp = sc, { a = {}, b = {}, sa = {}, sb = {}, eco = {} }
    c.ax, c.bx = S.lab.a[1], S.lab.b[1]
    c.field = S
    return true
end

-- units the referee has not seen yet in the cell: bought (near the lab, one was pending) or raised by a rez bot
local function Adopt(c, S, f)
    for _, uid in ipairs(UnitsIn(c)) do
        if not S.known[uid] and not Spring.GetUnitIsDead(uid) then
            local team = Spring.GetUnitTeam(uid)
            local side = (team == 0 and "a") or (team == 1 and "b") or nil
            local def = Spring.GetUnitDefID(uid)
            local s = def and Info(def)
            if side and s and not Spring.GetUnitIsBeingBuilt(uid) then
                S.known[uid] = true
                local rec = { uid = uid, def = def, s = s, side = side }
                c.units[side][#c.units[side] + 1] = rec
                unitCell[uid], unitSide[uid], unitDmg[uid] = c, side, 0
                Spring.GiveOrderToUnit(uid, CMD.FIRE_STATE, { 2 }, {})
                Spring.GiveOrderToUnit(uid, CMD.MOVE_STATE, { s.armed and 2 or 0 }, {})
                local x, _, z = Spring.GetUnitPosition(uid)
                local lab = S.lab[side]
                local P = S.pend[side]
                local st = S.st[side]
                if x and P[s.name] and P[s.name] > 0 and D2(x, z, lab[1], lab[2]) < 400 * 400 then
                    P[s.name] = P[s.name] - 1
                elseif f > c.t0 + 5 then
                    -- raised from a wreck
                    local hp, mhp = Spring.GetUnitHealth(uid)
                    st.rezzed, st.rezzed_n = st.rezzed + MCost(def), st.rezzed_n + 1
                    st.rez_hp0 = st.rez_hp0 + ((hp and mhp and mhp > 0) and hp / mhp or 0)
                end
            end
        end
    end
end

local function Buy(c, S, side, name)
    local def = UnitDefNames[name]
    if not def then return false end
    local cost = def.metalCost or 0
    if S.bank[side] < cost then return false end
    if S.cap and S.cap[side] < cost then return false end
    S.bank[side] = S.bank[side] - cost
    if S.cap then S.cap[side] = S.cap[side] - cost end
    local lab = S.lab[side]
    local k = (S.st[side].bought_n or 0)
    S.st[side].bought_n = k + 1
    Give(name, 1, side == "a" and 0 or 1, lab[1] + ((k % 5) - 2) * 45, lab[2] + ((floor(k / 5) % 5) - 2) * 45)
    S.pend[side][name] = (S.pend[side][name] or 0) + 1
    local st = S.st[side]
    st.bought = st.bought + cost
    st.bought_by[name] = (st.bought_by[name] or 0) + 1
    if name == REZ_NAME then st.rez_built = st.rez_built + 1 end
    return true
end

-- the side's state: alive lists by role
local function Roles(c, S, side)
    local R = { all = {}, line = {}, pound = {}, spam = {}, rez = {}, armed = {}, value = 0, byName = {} }
    local maxCost = 0
    for _, r in ipairs(Alive(c, side)) do
        if r.s.armed and not r.s.static and MCost(r.def) > maxCost then maxCost = MCost(r.def) end
    end
    local p = S.pol[side]
    for _, r in ipairs(Alive(c, side)) do
        if not r.s.static then
            R.all[#R.all + 1] = r
            local m = MCost(r.def)
            R.value = R.value + m
            R.byName[r.s.name] = (R.byName[r.s.name] or 0) + m
            if r.s.name == REZ_NAME then R.rez[#R.rez + 1] = r
            elseif r.s.armed then
                R.armed[#R.armed + 1] = r
                if r.s.name == POUND_NAME then R.pound[#R.pound + 1] = r
                elseif p.spam and r.s.name == p.spam then R.spam[#R.spam + 1] = r
                else R.line[#R.line + 1] = r end
            end
        end
    end
    return R
end

local function Pos(uid) local x, _, z = Spring.GetUnitPosition(uid); return x, z end
local function PosList(list)
    local out = {}
    for _, r in ipairs(list) do local x, z = Pos(r.uid); if x then out[#out + 1] = { r = r, x = x, z = z } end end
    return out
end
local function Near(P, x, z, rr)
    local r2 = rr * rr
    for _, q in ipairs(P) do if D2(q.x, q.z, x, z) <= r2 then return true end end
    return false
end
-- within any armed foe's reach + pad (each foe's own ground range): a wreck there cannot be worked, a rez bot there steps away
local function InReach(P, x, z, pad)
    for _, q in ipairs(P) do
        local rr = (q.r.s.range_g > 0 and q.r.s.range_g or q.r.s.range) + pad
        if D2(q.x, q.z, x, z) <= rr * rr then return true end
    end
    return false
end
local function Nearest(P, x, z)
    local best, bd
    for _, q in ipairs(P) do local d = D2(q.x, q.z, x, z); if not bd or d < bd then best, bd = q, d end end
    return best, bd and sqrt(bd) or nil
end

-- wrecks: track every feature's metal; a drop while one side's rez bot holds a RECLAIM job on it = that side's reclaim
local function Wrecks(c, S)
    local seen = {}
    for _, fid in ipairs(FeaturesIn(c)) do
        local m = Spring.GetFeatureResources(fid)
        if m and m > 0 then
            seen[fid] = true
            local w = S.W[fid]
            if not w then
                local x, _, z = Spring.GetFeaturePosition(fid)
                local rn = Spring.GetFeatureResurrect and Spring.GetFeatureResurrect(fid)
                local ud = rn and rn ~= "" and UnitDefNames[rn]
                S.W[fid] = { m = m, x = x or c.cx, z = z or c.cz, res = ud and ud.id or nil, ucost = ud and (ud.metalCost or 0) or 0 }
            else
                local dm = w.m - m
                local cl = S.claim[fid]
                if dm > 0 and cl and cl.cmd == CMD.RECLAIM then
                    S.st[cl.side].reclaimed = S.st[cl.side].reclaimed + dm
                    S.bank[cl.side] = S.bank[cl.side] + dm
                end
                w.m = m
            end
        end
    end
    for fid, w in pairs(S.W) do
        if not seen[fid] then
            local cl = S.claim[fid]
            if cl and cl.cmd == CMD.RECLAIM then
                S.st[cl.side].reclaimed = S.st[cl.side].reclaimed + w.m
                S.bank[cl.side] = S.bank[cl.side] + w.m
                S.gone.reclaim_tail = S.gone.reclaim_tail + w.m
            elseif not (cl and cl.cmd == CMD_RES) then
                S.gone.destroyed = S.gone.destroyed + w.m
            end
            S.W[fid], S.claim[fid] = nil, nil
        end
    end
end

local function Production(c, S, side, R, foeArmedP)
    local p = S.pol[side]
    -- OUR wreck metal: wrecks whose nearest armed unit is ours (the rez demand); work happens only where it is safe (Controls)
    local safeM = 0
    local myP = PosList(R.armed)
    for _, w in pairs(S.W) do
        local _, dm = Nearest(myP, w.x, w.z)
        local _, de = Nearest(foeArmedP, w.x, w.z)
        if dm and (not de or dm < de) then safeM = safeM + w.m end
    end
    local wantRez = p.rez_min or 0
    if (p.rez_per or 0) > 0 then wantRez = wantRez + floor(safeM / p.rez_per) end
    wantRez = min(wantRez, p.rez_max or 20)
    local armyV = 0
    for _, r in ipairs(R.armed) do armyV = armyV + MCost(r.def) end
    for _ = 1, 40 do
        local nRez = #R.rez + (S.pend[side][REZ_NAME] or 0)
        local pv = (R.byName[POUND_NAME] or 0) + (S.pend[side][POUND_NAME] or 0) * 320
        local sv = p.spam and ((R.byName[p.spam] or 0) + (S.pend[side][p.spam] or 0) * MCost(UnitDefNames[p.spam].id)) or 0
        local tot = armyV + 1
        local pick
        if nRez < wantRez then pick = REZ_NAME
        elseif (p.pound or 0) > 0 and pv < p.pound * tot then pick = POUND_NAME
        elseif p.spam and (p.spam_share or 0) > 0 and sv < p.spam_share * tot then pick = p.spam
        else pick = BRUTE_NAME end
        local ud = UnitDefNames[pick]
        if not ud or not Buy(c, S, side, pick) then break end
        if pick ~= REZ_NAME then armyV = armyV + (ud.metalCost or 0) end
    end
    return safeM, wantRez
end

local function Controls(c, S, side, R, F2, f)
    local p = S.pol[side]
    local foeArmed, foeRez, foeAll = F2.armed, F2.rez, F2.all
    local lab = S.lab[side]
    local pad = p.rez_pad or 0                  -- rez bots work wrecks out of every armed foe's range + pad
    local flee = pad - 40                        -- and step away inside range + flee
    -- main line (and spam that is not hunting)
    local tick = (f - c.t0) % MODE_EVERY == 0
    local line = {}
    for _, r in ipairs(R.line) do line[#line + 1] = r end
    local hunting = p.hunt == 1 and #foeRez > 0
    if not hunting then for _, r in ipairs(R.spam) do line[#line + 1] = r end end
    if tick and #line > 0 then
        if #foeArmed > 0 then DynConcave(c, f, line, foeArmed, p.army)
        elseif #foeAll > 0 and (f - c.t0) % 60 == 0 then
            local FP = PosList(foeAll)
            for _, r in ipairs(line) do
                local x, z = Pos(r.uid)
                if x then
                    local q = Nearest(FP, x, z)
                    if q then Spring.GiveOrderToUnit(r.uid, CMD.FIGHT, { q.x, Gy(q.x, q.z), q.z }, {}) end
                end
            end
        end
    end
    if (f - c.t0) % FOCUS_EVERY == 0 and #line > 0 and (p.army.focus or 1) > 0 then FocusSticky(c, f, line, foeAll, "sticky_nocap") end
    -- hunters
    if hunting and (f - c.t0) % 15 == 0 then
        local RP = PosList(foeRez)
        for _, r in ipairs(R.spam) do
            local x, z = Pos(r.uid)
            local q = x and Nearest(RP, x, z)
            if q then
                Spring.GiveOrderToUnit(r.uid, CMD_SET_TARGET, { q.r.uid }, {})
                Spring.GiveOrderToUnit(r.uid, CMD.MOVE, { q.x, Gy(q.x, q.z), q.z }, {})
            end
        end
    end
    -- pounders: 0.85 x range back from the nearest foe, toward our lab
    if #R.pound > 0 and (f - c.t0) % 30 == 0 then
        local AP, RP = PosList(foeArmed), PosList(foeRez)
        local tgtP = #AP > 0 and AP or PosList(foeAll)
        for _, r in ipairs(R.pound) do
            local x, z = Pos(r.uid)
            local q, d
            if x then q, d = Nearest(tgtP, x, z) end   -- (not `x and Nearest(...)`: that keeps one return value)
            if q then
                local rng = r.s.range_g > 0 and r.s.range_g or r.s.range
                local ux, uz = lab[1] - q.x, lab[2] - q.z
                local ud = max(1, sqrt(ux * ux + uz * uz))
                local tx, tz = Clamp(c, q.x + ux / ud * 0.85 * rng, q.z + uz / ud * 0.85 * rng)
                if D2(x, z, tx, tz) > 80 * 80 then Spring.GiveOrderToUnit(r.uid, CMD.MOVE, { tx, Gy(tx, tz), tz }, {}) end
                local pick
                if p.pound_rez == 1 then
                    local qr, dr = Nearest(RP, x, z)
                    if qr and dr <= rng then pick = qr end
                end
                if not pick and d <= rng then pick = q end
                if pick then Spring.GiveOrderToUnit(r.uid, CMD_SET_TARGET, { pick.r.uid }, {}) end
            end
        end
    end
    -- rez bots
    if #R.rez > 0 and (f - c.t0) % 30 == 0 then
        local AP = PosList(foeArmed)
        local count = {}
        for fid, cl in pairs(S.claim) do if cl.side == side then count[fid] = cl.n or 0 end end
        local mineP
        for _, r in ipairs(R.rez) do
            local x, z = Pos(r.uid)
            if x then
                local J = S.job[r.uid]
                if J and #(Spring.GetUnitCommands(r.uid, 1) or {}) == 0 then J = nil; S.job[r.uid] = nil end   -- done (raised / reclaimed / healed)
                if InReach(AP, x, z, flee) then
                    -- step away toward the lab
                    local ux, uz = lab[1] - x, lab[2] - z
                    local ud = max(1, sqrt(ux * ux + uz * uz))
                    local tx, tz = Clamp(c, x + ux / ud * STEP_BACK, z + uz / ud * STEP_BACK)
                    Spring.GiveOrderToUnit(r.uid, CMD.MOVE, { tx, Gy(tx, tz), tz }, {})
                    if J then S.job[r.uid] = nil end
                elseif not (J and S.W[J.fid] and not InReach(AP, S.W[J.fid].x, S.W[J.fid].z, pad)) and not (J and J.repair and Spring.GetUnitDefID(J.repair)) then
                    S.job[r.uid] = nil
                    -- repair first (rez_repair), else the nearest safe wreck with < 2 of ours on it
                    local did = false
                    if p.rez_repair == 1 then
                        mineP = mineP or PosList(R.armed)
                        local best, bd
                        for _, m in ipairs(mineP) do
                            local hp, mhp = Spring.GetUnitHealth(m.r.uid)
                            if hp and mhp and hp < 0.6 * mhp and not InReach(AP, m.x, m.z, pad) then
                                local dd = D2(m.x, m.z, x, z)
                                if dd < 450 * 450 and (not bd or dd < bd) then best, bd = m, dd end
                            end
                        end
                        if best then
                            Spring.GiveOrderToUnit(r.uid, CMD.REPAIR, { best.r.uid }, {})
                            S.job[r.uid] = { repair = best.r.uid }
                            did = true
                        end
                    end
                    if not did then
                        local best, bd
                        for fid, w in pairs(S.W) do
                            local cl = S.claim[fid]
                            if (count[fid] or 0) < 2 and not (cl and cl.side ~= side and (cl.n or 0) > 0) and not InReach(AP, w.x, w.z, pad) then
                                local dd = D2(w.x, w.z, x, z)
                                if not bd or dd < bd then best, bd = fid, dd end
                            end
                        end
                        if best then
                            local w = S.W[best]
                            local mode = p.rez_mode or "res"
                            local cmd = CMD.RECLAIM
                            if w.res and (mode == "res" or (mode == "mix" and w.ucost >= 200)) then cmd = CMD_RES end
                            Spring.GiveOrderToUnit(r.uid, cmd, { best + Game.maxUnits }, {})
                            S.job[r.uid] = { fid = best, cmd = cmd }
                            local cl = S.claim[best]
                            if not cl or cl.side ~= side then cl = { side = side, cmd = cmd, n = 0 } end
                            cl.side, cl.cmd, cl.n = side, cmd, (cl.n or 0) + 1
                            S.claim[best] = cl
                            count[best] = cl.n
                        end
                    end
                end
            end
        end
    end
end

function F.Step(c, f)
    local S = c.field
    if not S.init then
        S.init = true
        for _, side in ipairs({ "a", "b" }) do for _, r in ipairs(c.units[side]) do S.known[r.uid] = true end end
        if not Spring.GetFeatureResurrect then Say("field: no Spring.GetFeatureResurrect -- every wreck is reclaimed") end
    end
    if (f - c.t0) % 15 == 0 then Adopt(c, S, f); Wrecks(c, S) end
    local R = { a = Roles(c, S, "a"), b = Roles(c, S, "b") }
    local ORDER = (floor((f - c.t0) / 30) % 2 == 0) and { "a", "b" } or { "b", "a" }   -- alternate who acts first (team bias, 2026-12-17)
    local P = { a = { armed = R.a.armed, rez = R.a.rez, all = R.a.all }, b = { armed = R.b.armed, rez = R.b.rez, all = R.b.all } }
    if (f - c.t0) % 30 == 0 then
        -- income, then buying; rez bots that died since the last tick
        for _, side in ipairs(ORDER) do
            S.bank[side] = S.bank[side] + (c.sc.income or 100)
            if (c.sc.spend or 0) > 0 then
                -- build power: the labs can turn at most sc.spend metal/s into units (capacity does not bank beyond one dear unit)
                S.cap = S.cap or { a = 0, b = 0 }
                S.cap[side] = min(S.cap[side] + c.sc.spend, max(c.sc.spend, 400))
            end
            local foe = side == "a" and "b" or "a"
            local safeM, want = Production(c, S, side, R[side], PosList(R[foe].armed))
            S.last = S.last or {}
            S.last[side] = { safe = safeM, want = want }
        end
        Leash(c, R.a.all, f)
        Leash(c, R.b.all, f)
        -- claims whose rez bots are gone
        local live = {}
        for uid, J in pairs(S.job) do
            if Spring.GetUnitDefID(uid) and not Spring.GetUnitIsDead(uid) then if J.fid then live[J.fid] = (live[J.fid] or 0) + 1 end
            else S.job[uid] = nil end
        end
        for fid, cl in pairs(S.claim) do
            cl.n = live[fid] or 0
            if cl.n == 0 and cl.cmd == CMD_RES then cl.cmd = "idle" end
            if cl.n == 0 and cl.cmd == CMD.RECLAIM and not S.W[fid] then S.claim[fid] = nil end
        end
    end
    if (f - c.t0) % FIRE_EVERY == 0 then SampleFire(c, f, R.a.armed, "a"); SampleFire(c, f, R.b.armed, "b") end
    for _, side in ipairs(ORDER) do Controls(c, S, side, R[side], P[side == "a" and "b" or "a"], f) end
    if (f - c.t0) % 450 == 0 then F.Tick(c, S, R, f) end
    if f - c.t0 >= (c.sc.field_s or 300) * 30 then EndFight(c, f, "timeout") end
end

function F.Tick(c, S, R, f)
    local wm, wa, wb = 0, 0, 0
    local AP, BP = PosList(R.a.armed), PosList(R.b.armed)
    for _, w in pairs(S.W) do
        wm = wm + w.m
        if not InReach(BP, w.x, w.z, SAFE_PAD) then wa = wa + w.m end
        if not InReach(AP, w.x, w.z, SAFE_PAD) then wb = wb + w.m end
    end
    local row = { t = floor((f - c.t0) / 30), wm = floor(wm), wa = floor(wa), wb = floor(wb) }
    for _, side in ipairs({ "a", "b" }) do
        local st, Rs = S.st[side], R[side]
        local near = 0
        for _, q in ipairs(side == "a" and AP or BP) do if D2(q.x, q.z, c.cx, c.cz) < 800 * 800 then near = near + MCost(q.r.def) end end
        local by = {}
        for n, v in pairs(Rs.byName) do by[n] = floor(v) end
        row[side] = { bank = floor(S.bank[side]), army = floor(Rs.value), by = by, rez = #Rs.rez, rec = floor(st.reclaimed), res = floor(st.rezzed),
                      near = floor(near) }
    end
    S.tl[#S.tl + 1] = row
end

function F.Row(c, f)
    local S = c.field
    Wrecks(c, S)
    local out = { tl = S.tl, wreck_left = 0, reclaim_tail = floor(S.gone.reclaim_tail), destroyed = floor(S.gone.destroyed),
                  income = c.sc.income or 100, lab = c.sc.lab or 1600, pol = c.sc.pol_label }
    for _, w in pairs(S.W) do out.wreck_left = out.wreck_left + w.m end
    out.wreck_left = floor(out.wreck_left)
    local total = 0
    for _, side in ipairs({ "a", "b" }) do total = total + S.st[side].reclaimed + S.st[side].rezzed end
    for _, side in ipairs({ "a", "b" }) do
        local R = Roles(c, S, side)
        local st = S.st[side]
        local alive = {}
        for _, r in ipairs(R.all) do alive[r.s.name] = (alive[r.s.name] or 0) + 1 end
        local dead = 0
        for _, r in ipairs(c.units[side]) do
            if r.s.name == REZ_NAME and not (Spring.GetUnitDefID(r.uid) and not Spring.GetUnitIsDead(r.uid)) then dead = dead + 1 end
        end
        out[side] = { score = floor(R.value + S.bank[side]), bank = floor(S.bank[side]), army = floor(R.value), alive = alive,
                      bought = floor(st.bought), bought_by = st.bought_by, reclaimed = floor(st.reclaimed), rezzed = floor(st.rezzed),
                      rezzed_n = st.rezzed_n, rez_hp0 = st.rezzed_n > 0 and st.rez_hp0 / st.rezzed_n or -1, rez_built = st.rez_built,
                      rez_lost = dead, field_share = total > 0 and (st.reclaimed + st.rezzed) / total or 0, last = S.last and S.last[side] }
    end
    c.field = nil
    return out
end

return F
