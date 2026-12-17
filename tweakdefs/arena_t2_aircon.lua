-- tweakdefs/arena_t2_aircon.lua (2026-12-16, user: "For the combat sim give t2 air cons a tweak def for 10k bp and 10k build range"):
-- every T2 air constructor gets 10,000 build power and 10,000 build range.  combat_arena.py applies it to every arena game by default
-- (--no-arena-tweakdefs to leave it out); other matches can use it with METALBOT_TWEAKDEFS=tweakdefs/arena_t2_aircon.lua.
-- (BAR unit defs are lower-case here: workertime = build power, builddistance = build range.  Reclaim / repair / resurrect speeds that a
-- def does not set itself follow workertime.)
for _, name in ipairs({ "armaca", "coraca", "legaca", "leghaca" }) do
    local d = UnitDefs[name]
    if d then
        d.workertime = 10000
        d.builddistance = 10000
    end
end
