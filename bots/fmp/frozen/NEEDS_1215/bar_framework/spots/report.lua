-- bar_framework/spots/report.lua  (2026-12-10, the Supreme bot: [SUP] rows that supreme_report.py reads)
--   [SUP] row t=<s> since=<s> mex=<ours t1>/<ours t2>/<our land spots> geo=<t1>/<t2>/<ours> m=<income>/<pull>/<bank> e=<income>/<pull>/<bank>
--         bp=<total>/<idle> com=.. con=.. con2=.. nano=.. trans=.. rez=.. labs=.. jobs=.. fly=<flights>/<failed> nanomv=.. bind=<what binds>
--   [SUP] milestone <name> t=<s> since=<s>       all_mex (every land spot on our side taken), all_t2, all_geo_t2
-- t = game seconds; since = seconds since the bots started (the team merge takes 10-18 s of game time first).
local M = {}

M.CFG = { EVERY = 300 }

function M.New(S)
    local R = { lastF = -1e9, done = {} }

    local function bind()
        local m, e = S.res.m, S.res.e
        if m.cur < 0.05 * m.stor and m.pull > m.inc * 1.05 then return "metal" end
        if e.cur < 0.05 * e.stor and e.pull > e.inc * 1.05 then return "energy" end
        if (S.flyDemand or 0) >= 2 then return "transports" end
        if m.cur > 0.3 * m.stor then return "buildpower" end
        return "none"
    end

    function R.Tick(frame)
        local map = S.map
        local t1, t2, gt1, gt2, gOurs = 0, 0, 0, 0, 0
        for _, s in ipairs(map.mex) do
            if s.ours and s.state == "t1" then t1 = t1 + 1 end
            if s.ours and s.state == "t2" then t2 = t2 + 1 end
        end
        for _, g in ipairs(map.geo) do
            if g.ours then
                gOurs = gOurs + 1
                if g.state == "t1" then gt1 = gt1 + 1 elseif g.state == "t2" then gt2 = gt2 + 1 end
            end
        end
        local t, since = frame / 30, (frame - (S.startF or 0)) / 30
        local function mile(name, cond)
            if cond and not R.done[name] then
                R.done[name] = frame
                S.log(string.format("[SUP] milestone %s t=%.0f since=%.0f", name, t, since))
            end
        end
        -- built units only: a spot is "taken" when its extractor stands
        mile("all_mex", map.ourMex > 0 and S.builtSpots.t1 + S.builtSpots.t2 >= map.ourMex)
        mile("all_t2", map.ourMex > 0 and S.builtSpots.t2 >= map.ourMex)
        mile("all_geo_t2", gOurs > 0 and S.builtSpots.geo2 >= gOurs)
        if frame - R.lastF < M.CFG.EVERY then return end
        R.lastF = frame
        if frame - (R.leftF or -1e9) >= 1800 then          -- once a minute: the spots / geos not yet T2, and why they may be stuck
            R.leftF = frame
            local left = {}
            for _, s in ipairs(map.mex) do
                if s.ours and s.state ~= "t2" then
                    local nw = 0
                    for _ in pairs(s.noWalk or {}) do nw = nw + 1 end
                    left[#left + 1] = string.format("%.0f,%.0f:%s%s%s", s.x, s.z, s.state, nw > 0 and ("/nowalk" .. nw) or "",
                        s.needReclaim and "/reclaim" or "")
                end
            end
            for _, g in ipairs(map.geo) do
                if g.ours and g.state ~= "t2" then left[#left + 1] = string.format("geo %.0f,%.0f:%s", g.x, g.z, g.state) end
            end
            if #left > 0 then S.log(string.format("[SUP] left %s %d: %s", S.Clock(frame), #left, table.concat(left, " "))) end
        end
        local m, e = S.res.m, S.res.e
        local c = S.count
        local jk = {}
        for _, j in ipairs(S.tasks.Active()) do
            local k = (j.kind or "?") .. (j.uid and "+" or "-") .. (j.state == "fly" and "f" or "")
            jk[k] = (jk[k] or 0) + 1
        end
        local jl = {}
        for k, v in pairs(jk) do jl[#jl + 1] = k .. v end
        table.sort(jl)
        S.log(string.format("[SUP] row t=%.0f since=%.0f mex=%d/%d/%d built=%d/%d geo=%d/%d/%d m=%.0f/%.0f/%.0f e=%.0f/%.0f/%.0f bp=%.0f/%.0f "
            .. "com=%d con=%d con2=%d nano=%d trans=%d rez=%d labs=%d jobs=%d fly=%d/%d nanomv=%d bind=%s jobk=%s",
            t, since, t1, t2, map.ourMex, S.builtSpots.t1, S.builtSpots.t2, gt1, gt2, gOurs, m.inc, m.pull, m.cur, e.inc, e.pull, e.cur,
            S.bpTotal or 0, S.bpIdle or 0,
            c.commander or 0, c.con or 0, c.con2 or 0, c.nano or 0, c.transport or 0, c.rez or 0, c.lab or 0, #S.tasks.Active(),
            S.logistics.flights, S.logistics.flightsFailed, S.logistics.nanoMoves, bind(), table.concat(jl, ",")))
    end

    return R
end

return M
