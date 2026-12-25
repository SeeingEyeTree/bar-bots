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
