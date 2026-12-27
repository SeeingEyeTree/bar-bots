# Spectator HUD with Phi and metal-equivalent rows

A copy of BAR's Spectator HUD (brought over from the old MetalBot folder). Install: `.\spectator_phi\install.ps1` (`-Remove` to undo),
then enable "Spectator HUD" (F11) in a replay or as a spectator.

- **Phi / PhA / PhE:** position value, `phi_model.lua` (`phi_log.py` reads the `[PHI]` rows).
- **MqP, metal equivalent produced:** metal produced + energy produced / (energy per metal). Metal alone undercounts T2, which costs more
  energy. Pick the eco in the dropdown under the HUD (saved between games), model in `meq_model.lua`:

| Eco | Metal from | Energy from | 1 metal = |
|---|---|---|---|
| Full Metal Plate | T1 mex, 2.37 m/s | wind, 25 e/s | 13.6 energy |
| AFUS | T2 converter, 600 e -> 10.3 m | Advanced Fusion | 77 energy |

Both price the buildings that make each income by their metal, energy and build time (nanos), solved together; see
`bar_framework/unit_value.lua` for the reasoning. Energy the converters drew is subtracted, because the metal they made is already counted.
That is added up once a game-second while the widget runs, so enable it from the start: turned on late, MqP counts earlier converted
energy twice. Reclaimed and wasted resources count as produced, as in the MP / EP rows. Build power spent is not in MqP.

# Ground Maps

`gui_ground_maps.lua` (+ `bar_framework/ground_math.lua`, `ground_picture.lua`: the same code the bots run) draws the control map or the raid map on the ground while you watch a replay or spectate; it takes itself out in a game you play.
Install: `.\spectator_phi\install_ground_maps.ps1` (`-Remove` to undo).  What the maps mean: `knowledge/learning/studies/2026-12-26_paths_to_value.md` section 10.

- Panel (drag by its title): Control / Front / Go / Air, map off, which side, "What they know" (that side's own scouting, remembered from the moment the widget runs) or "Everything".  Chat: `/luaui groundmap control | raid | front | air | trust | value | ground | off | next | side | fog`.
- Raid map: rings = the edges of their eco a group can raid before it is outgunned, with what it can kill there (thousand metal, by the project's prices: eco = cost + 60 s of income, build power 3 x cost + its work); the line = the way to the best one.
- Front map: what the side's tanks out in front (over 1300 from its eco) shut off for a raid of 8. Blue = the front is there first, red = the raid is, yellow = the quickest ways in and the seconds the front costs the raid, "SHUT" = none. `/luaui groundmap 16` = for a raid of 16. Study: `knowledge/learning/studies/2026-12-26_front_control.md`.
- Air map: who has the air = fighters within 1,700 (6 s of a T1 fighter, 4.5 s of a T2 one) and within 20 s, both, + what the air labs can add. Blue ours in both, orange theirs, grey contested (even, or ours now and theirs soon); a T2 fighter counts 1.8; AA on the ground counts as fighters unless the other side's Shurikens and Wasps can stop it. **Red = our fighters hold it, but there is AA we cannot stop.** White rings = their AA, with Shurikens / Wasps there / needed. "Lab time free for Shurikens" = what can go to air-to-ground for a minute while still matching them if all their labs make fighters. "6-11" = known - at most; a purple line = not sure, they may have enough more to change it (`bar_framework/air_count.lua`). At each group of theirs (S, and W = Wasps in time / needed to kill it before it can be 1,300 from this side's eco, with the seconds, when the side has some): Shurikens there in 20 s / needed to stop it alone (green = enough, and their fighters do not have the air there). The control map counts the air too; the button "ground only" takes it out.
- Trust map: purple = a raid we do not see may be there, with the chance; rings = where a group was lost and how long ago. In "Everything" a red `*` is where the hidden tanks really are. On the other maps the likely places are purple squares. Study: `knowledge/learning/studies/2026-12-26_air_and_trust_maps.md`.
- **Four maps on the panel since 2026-12-27:** Control, Front, Go, Air. The button "Trust + scouting" (`/luaui groundmap marks`) puts on each of them: purple squares where tanks may hide, rings where a group was lost, SCOUT = the likeliest places to look. Raid, Trust and Value have no button any more, the commands below still work.
- Go map (`/luaui groundmap go`): Growth x Raid. Full orange = a growing place of theirs a party of ours can get into and stay at (GO, % of their growth, seconds there), full red = ours that theirs can (GUARD); hollow = cannot; "air!" = Shurikens can stop it.
- Raid map: their labs are not counted; amber = their Shurikens could stop the raid there.
- Value map, first view **Growth** (`/luaui groundmap growth`): where each side's next eco comes from (new eco of the last minute + cons at work), in % of that side's growth; hollow = beside working labs, for a nuke or artillery.
- Value map, **Stands there** (`/luaui groundmap stands`): what is worth fighting over, as a share of all each side has. Glow = closer to more value, filled = what stands there, hollow = room to build, button "+ reclaim" (`/luaui groundmap reclaim`, off at first): green = wrecks ("+1.8k soon" = what the fight there is likely to leave). Study: `knowledge/learning/studies/2026-12-27_what_is_worth_fighting_over.md`.
- Control v Front: control = if both sides send everything there, who has army left; front = does the front alone get there before a raid of 8. Ground can be ours by control and still open to a raid (picture: `knowledge/learning/studies/data_2026-12-26_clock/maps/control_v_front_game17_815.png`).
- Viewing one side only, the map is that side's and the other side's memory waits; go back to the full view for both. (Until 2026-12-26 the widget crashed there: "Invalid allyTeam".)
- Raid with units selected = the map for just those units; nothing selected = the best of all groups that can dive.
- New map about once a game second, ~65 ms of work spread over frames.  Checked against the paper maps at 3 moments, both sides: raid open / closed the same on 97-98% of the squares, control the same colour on 92-98%.
- `strength_table.py` rebuilds `bar_framework/unit_strength.lua` from `knowledge/combat/unit_stats.json`.
