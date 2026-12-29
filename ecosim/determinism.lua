-- ecosim/determinism.lua -- the same game for the same seed, in every process (shared by runner.lua and game_runner.lua).
--   dofile(root .. "ecosim/determinism.lua")()      -- installs the deterministic `pairs` and turns the JIT off
return function()
    -- DETERMINISTIC ITERATION (ported from MetalBot 2026-12-13, on in every run).  LuaJIT seeds its string hash from OS randomness
    -- per Lua state, and hashes table / function keys by address, so `pairs` visits string- and object-keyed tables in a different
    -- order in every process.  Any loop that keeps "the first / best" with a tie, or acts in visit order, then makes a different
    -- choice, and the run diverges (MetalBot: the same bot + seed gave income at 20:00 of 1709-2483).  A table whose keys are all
    -- numbers / booleans already iterates the same way in every run (they hash by value): passed through untouched (fast).  Any
    -- other table's keys are sorted (numbers < strings < booleans < the rest).  Table / function keys are ranked by when `pairs`
    -- first met them.  ECOSIM_NONDETERMINISTIC=1 turns it off; ECOSIM_PAIRS_STATS=1 prints how many pairs() calls took which path.
    -- (`--deterministic` / args.deterministic, KPF 36, is now the default and a no-op.)
    -- JIT OFF: LuaJIT's hot counters are hashed by bytecode address and compiled code does not always give the interpreter's float
    -- bits, so ~1 run in 7 parted from the rest; with the JIT off 40 of 40 runs were identical and a game ran faster (the bot's code
    -- is branchy).  ECOSIM_JIT=1 turns it back on.
    local function EnvOn(name) local v = os.getenv and os.getenv(name); return v ~= nil and v ~= "" and v ~= "0" end
    if jit and not EnvOn("ECOSIM_JIT") then jit.off(); jit.flush() end
    if not EnvOn("ECOSIM_NONDETERMINISTIC") then
        local rawpairs, rawnext, type, sort = pairs, next, type, table.sort
        local RANK = { number = 1, string = 2, boolean = 3 }
        local seq, nseq = setmetatable({}, { __mode = "k" }), 0      -- object key -> first-seen number
        local stats = EnvOn("ECOSIM_PAIRS_STATS") and { fast = 0, sorted = 0, objects = 0, sites = {}, calls = {} } or nil
        -- ECOSIM_PAIRS_SHUFFLE=<n>: a different but repeatable order (sorted, then shuffled by a private generator seeded with n;
        -- math.random is not touched).  ECOSIM_PAIRS_SHUFFLE_SITE=<file:line>[,...] limits it to pairs() calls made at those lines.
        local shuffleSeed = os.getenv and tonumber(os.getenv("ECOSIM_PAIRS_SHUFFLE") or "")
        local shuffleSites
        if shuffleSeed and os.getenv("ECOSIM_PAIRS_SHUFFLE_SITE") then
            shuffleSites = {}
            for site in string.gmatch(os.getenv("ECOSIM_PAIRS_SHUFFLE_SITE"), "[^,]+") do shuffleSites[site] = true end
        end
        local rs = (shuffleSeed or 1) * 2654435761 % 2147483647
        if rs == 0 then rs = 1 end
        local function srand(n)                       -- Park-Miller, private to the shuffle
            rs = rs * 16807 % 2147483647
            return 1 + rs % n
        end
        local function CallSite()
            local info = debug.getinfo(3, "Sl")
            return info and (info.short_src .. ":" .. (info.currentline or 0)) or "?"
        end
        local function less(a, b)
            local ta, tb = type(a), type(b)
            if ta ~= tb then return (RANK[ta] or 9) < (RANK[tb] or 9) end
            if ta == "number" or ta == "string" then return a < b end
            if ta == "boolean" then return (not a) and b end
            return seq[a] < seq[b]
        end
        local function iter(keys)
            local i, t = 0, keys.t
            return function()
                i = i + 1
                local k = keys[i]
                if k == nil then return nil end
                return k, t[k]
            end
        end
        pairs = function(t)
            local mt = getmetatable(t)
            if mt and mt.__pairs then return rawpairs(t) end
            local keys, n, kind = nil, 0, 0           -- kind: 0 numbers / booleans only, 1 + strings, 2 + objects
            for k in rawnext, t do
                local tk = type(k)
                if tk == "string" then
                    if kind < 1 then kind = 1 end
                elseif tk ~= "number" and tk ~= "boolean" then
                    kind = 2
                end
                n = n + 1
            end
            if kind == 0 then
                if stats then stats.fast = stats.fast + 1 end
                return rawnext, t, nil
            end
            keys = { t = t }
            local objs
            n = 0
            for k in rawnext, t do
                n = n + 1; keys[n] = k
                local tk = type(k)
                if tk ~= "number" and tk ~= "string" and tk ~= "boolean" and not seq[k] then
                    objs = objs or {}; objs[#objs + 1] = k
                end
            end
            if objs then
                -- unseen object keys get the next numbers in the order this walk met them (repeatable only if one is new per walk)
                for _, k in ipairs(objs) do nseq = nseq + 1; seq[k] = nseq end
                if stats then
                    stats.objects = stats.objects + 1
                    local info = debug.getinfo(2, "Sl")
                    local site = info and (info.short_src .. ":" .. (info.currentline or 0)) or "?"
                    stats.sites[site] = (stats.sites[site] or 0) + #objs
                end
            end
            if stats then
                stats.sorted = stats.sorted + 1
                if n > 1 then local site = CallSite(); stats.calls[site] = (stats.calls[site] or 0) + 1 end
            end
            if kind == 1 then
                local allStr = true
                for i = 1, n do if type(keys[i]) ~= "string" then allStr = false; break end end
                if allStr then sort(keys) else sort(keys, less) end
            else
                sort(keys, less)
            end
            if shuffleSeed and n > 1 and (not shuffleSites or shuffleSites[CallSite()]) then
                for i = n, 2, -1 do local j = srand(i); keys[i], keys[j] = keys[j], keys[i] end
            end
            return iter(keys)
        end
        if stats then
            ECOSIM_PAIRS_STATS_REPORT = function()
                local rows = {}
                for site, n in rawpairs(stats.sites) do rows[#rows + 1] = { site, n } end
                sort(rows, function(a, b) return a[2] > b[2] end)
                local out = { string.format("[PAIRS] fast %d, sorted %d, with new object keys %d", stats.fast, stats.sorted, stats.objects) }
                for i = 1, math.min(25, #rows) do out[#out + 1] = string.format("[PAIRS]   %6d object keys first met at %s", rows[i][2], rows[i][1]) end
                local crow = {}
                for site, n in rawpairs(stats.calls) do crow[#crow + 1] = { site, n } end
                sort(crow, function(a, b) return a[2] > b[2] end)
                for i = 1, #crow do out[#out + 1] = string.format("[PAIRS-SITE] %d %s", crow[i][2], crow[i][1]) end
                return table.concat(out, "\n")
            end
        end
    end
end
