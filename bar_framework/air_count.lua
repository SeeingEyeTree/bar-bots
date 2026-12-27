-- air_count.lua -- how much air and AA do they have: what we know of, and at most (#346, user 2026-12-27: count them when you see them, take off what you killed, see how many were added by the next look).
-- ORDERS NOTHING.  Used by the replay widget's Air map only; no bot uses it.
--   local N = AC.New{ Kind = ground_picture's Kind }     N.Step(clock, frame) after the clock's step     N.Dead(uid, frame)
--   N.Air(frame, hx, hz) -> known, more      the lists GM.Air takes ({ sh, fig, aa, labs }); more = at most: the same, each weighing more; hx, hz = their base (where they are put when we know of none)
--   N.n = { sh = {known, at most}, fig = , wasp = , aa = }      (Wasps: known only, too few in the recordings to tell how many more there are)
--   N.t2 = T2 fighters among the known      known = every one seen, less those we saw die, for MEM_S
-- At most = MUL x known + ADD + what they added a second lately x the time since the last new one.  Measured on 36 recordings, half of them not used for the numbers: true in 86-87%.
-- A square of the Air map that this would not change: called ours and is not 4%; one it would change: 37%.  (knowledge/learning/studies/2026-12-26_air_and_trust_maps.md)
local M = {}
M.P = { MEM_S = 300, DIED_S = 4, RATE_S = 180, SINCE_S = 120, MUL = { sh = 1, fig = 1.1, wasp = 1, aa = 1.5 }, ADD = { sh = 3, fig = 3, wasp = 0, aa = 4 }, FROM_S = 180, FULL_S = 360, SPEED = { sh = 270, fig = 300, wasp = 159, aa = 0 } }   -- FROM_S .. FULL_S: ADD grows in (checked from 6:00 on only)
local max, min = math.max, math.min
function M.New(X)
    local P, N = M.P, { n = {} }
    local seen, first, towers = {}, { sh = {}, fig = {}, wasp = {}, aa = {} }, {}
    local labs = {}
    local function What(def) local k = X.Kind(def); return k.sh and "sh" or k.fig and "fig" or k.wasp > 0 and "wasp" or k.aa > 0 and "aa" or nil, k end
    local function New(w, uid, f) if not first[w][uid] then first[w][uid] = f end end
    function N.Step(clock, frame)
        for uid, t in pairs(clock.tracks) do
            if t.seen and t.def then
                local w, k = What(t.def)
                if w then seen[uid] = { w = w, x = t.x, z = t.z, v = w == "aa" and k.aa or k.speed, q = w == "aa" and k.fury or w == "fig" and k.figs or w == "wasp" and k.wasp or 1, hp = k.hp, f = frame }; New(w, uid, frame) end
            end
        end
        towers, labs = {}, {}
        for uid, b in pairs(clock.builds) do local w, k = What(b.def); if k.airlab then labs[#labs + 1] = { b.x, b.z, 1, uid } elseif w == "aa" then towers[#towers + 1] = { x = b.x, z = b.z, v = k.aa, q = k.fury, hp = k.hp, uid = uid }; New(w, uid, frame) end end
        for uid, s in pairs(seen) do if frame - s.f > P.MEM_S * 30 then seen[uid] = nil end end
    end
    function N.Dead(uid, frame) local s = seen[uid]; if s and frame - s.f <= P.DIED_S * 30 then seen[uid] = nil end end      -- (one that dies unseen: we do not know)
    function N.Air(frame, hx, hz)
        local known, more = { sh = {}, fig = {}, wasp = {}, aa = {} }, { sh = {}, fig = {}, wasp = {}, aa = {} }
        local ids = {}
        N.t2 = 0
        for uid in pairs(seen) do ids[#ids + 1] = uid end
        table.sort(ids)
        for _, uid in ipairs(ids) do local s = seen[uid]; local l = known[s.w]; l[#l + 1] = { s.x, s.z, s.v, s.q, s.hp, s.w == "aa" and s.v >= 5 }; if s.w == "fig" and s.q > 1 then N.t2 = N.t2 + 1 end end
        table.sort(towers, function(a, b) return a.uid < b.uid end)
        for _, b in ipairs(towers) do known.aa[#known.aa + 1] = { b.x, b.z, b.v, b.q, b.hp, b.v >= 5 } end
        for w, l in pairs(known) do
            local new, last = 0, nil
            for _, f in pairs(first[w]) do if frame - f <= P.RATE_S * 30 then new = new + 1 end; last = max(last or f, f) end
            local grow = max(0, min(1, (frame / 30 - P.FROM_S) / (P.FULL_S - P.FROM_S)))
            local most = #l + ((P.MUL[w] - 1) * #l + P.ADD[w] + new / P.RATE_S * min(P.SINCE_S, last and (frame - last) / 30 or P.SINCE_S)) * grow
            N.n[w] = { #l, most }
            if #l == 0 then if most > 0 then more[w][1] = w == "aa" and { hx, hz, most, most * 0.15, most * 800, false } or { hx, hz, P.SPEED[w], most } end
            else local q = most / #l; for i, u in ipairs(l) do more[w][i] = w == "aa" and { u[1], u[2], u[3] * q, u[4] * q, u[5] * q, u[6] } or { u[1], u[2], u[3], u[4] * q } end end
        end
        table.sort(labs, function(a, b) return a[4] < b[4] end)                       -- (air labs: those we know, and one more)
        local g = max(0, min(1, (frame / 30 - P.FROM_S) / (P.FULL_S - P.FROM_S)))
        known.labs, more.labs = labs, {}
        for i, l in ipairs(labs) do more.labs[i] = { l[1], l[2], 1 + g / #labs } end
        if #labs == 0 and g > 0 then more.labs[1] = { hx, hz, g } end
        N.n.labs = { #labs, #labs + g }
        return known, more
    end
    return N
end
return M
