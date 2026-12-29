-- t2_wasp_flak (2026-12-13, CORE_v5_WASP; user: "Test a bot with t2 units. I think wasps and flack trucks is what I want to try" -- Wasps as a
-- strike force, flak trucks escort the Wasps): Wasp squads strike eco / build power (unit_runtime WASP_STRIKE, bar_framework/wasp_strike.lua),
-- flak trucks drive under the biggest squad; Brutes and a few Pounders hold the ground.  Wasps come from T2 air plants (an air con places
-- them), flak trucks from T2 vehicle plants.
local M = {}
M.name = "t2_wasp_flak"
M.intent = [=[T2: Wasp strike squads on eco / build power, flak trucks under them against fighters; Brutes hold the front.]=]
M.control = [=[wasp_strike: gunship squads (strike model, hunt, repair at the air plant); flak escort; Brutes raid (click_army).]=]
M.suggestedShare = [=[80]=]
M.plan = { army = "raid", survive = false, support = "unless_raided", raid_groups = 3, batch = true, prod_s = 3 }   -- (air_prep / air_allin tried 2026-12-13: Wasps +40%, flak trucks -85%, income at 20:00 -34% in eco_sim: off)
M.units = {
  { n = "corape", share = 0.50, note = [=[Wasp: the strike force (wasp_strike)]=] },
  { n = "corsent", share = 0.22, note = [=[flak truck: escorts the Wasps]=] },
  { n = "corraid", share = 0.22, note = [=[Brute: holds the ground]=], behaviors = { "brute_raid" } },
  { n = "corlevlr", share = 0.06, note = [=[Pounder: walls]=], behaviors = { "range_kite" } },
}
M.extras = { { n = "corcrwh", behaviors = { "dragon_raid", "dragon_defend" }, note = [=[Sink Dragons]=] } }
return M
