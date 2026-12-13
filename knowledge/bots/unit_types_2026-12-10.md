# Unit types: order by type, role or name for any faction (2026-12-10)

**Why.** This is a first step toward an Armada bot. The user said most of the two factions is the same, with a few different units.
A bot should be able to say what it wants as a **type** ("a T1 light raider", "a T1 bomber") or a **role**, and get its own
faction's unit. The user's rule for units that have no direct equivalent: "just skip as special cases".

## What it is

| Piece | Where |
|---|---|
| Features, model, export, report | `unit_types.py` (`extract`, `fit`, `export`, `report [codes]`, `all`) |
| Viewer / tuner / curator | `unit_types_editor.html` (data: `python unit_types_index.py` -> `unit_types_editor/unit_types_index.js`) |
| Data | `knowledge/unit_types/`: `features.json`, `model.json`, `weights.json`, `types.json` (curated, saved from the editor), and the seed `seed_bar_py_env_2026-05-28.json` |
| Lua lookup | `bar_framework/unit_types.lua` + the generated `unit_types_data.lua`; macro_runtime `RESOLVE_UNITS` (off by default) |

**Where it came from.** It is ported from bar-py-env:
- `scripts/extract_unit_features_v2.py`;
- `cluster_units_v3.py`: per-tier k-means, with weighted and standardised features;
- `bar_env/data/bar_unit_clusters.json`: 20 hand-named clusters over 86 land combat units. Its names seed the new clusters when the
  members overlap (Jaccard >= 0.34).

What changed from bar-py-env:
- **Data source.** It reads the *installed* BAR archive through `extract_unit_catalog.py`'s reader, so the stats are current. Only
  units that some lab or con can build are kept, plus the base commanders.
- **Scope.** Every T1 mobile unit (land, sea, air), T2 air and T2 land, and T3, for Armada, Cortex and Legion. Units are grouped by
  tier and domain (`t1_land`, `t1_sea`, `t1_air`, `t2_air`, `t2_land`, `t3`; T3 is one group across all domains), and each group is
  fitted on its own. T2 sea is not included yet.
- **No range bins.** v3 had `range_tier` (0-400, 400-900 ...) at a high weight. The user asked for it to go: it put Wasp (410) and
  Roughneck (380) either side of the 400 line, which was 4.07 of their 4.95 distance, so Hornet came out as Wasp's counterpart. Log
  `max_range` (weight 2) carries range now.
- **Spiders are their own chassis** (`mc_SPIDER`, movement classes `TBOT*` / `HTBOT*`), weighted 2.5. Climbing cliffs is a real trait.
  Before this they counted as plain bots, so Termite paired by role with Gunslinger / Phalanx instead of with Recluse.
- **Turn rate is weighted 0.3.** Bots turn at about 1270 and heavy tanks at about 520, so turn rate counted bot vs tank a second time
  on top of the chassis. Raising every chassis weight instead was tried: it fixes Termite but pushes Arbiter (a bot) further from
  Ambassador / Negotiator (tanks).
- **Stealth keeps its weight** (the user: "that is a real difference to consider").
- **DPS.** DPS = damage x **burst x projectiles** / reload (the old tool left out burst). It is split into ground and air DPS by the
  mount's target category (`VTOL` = air only, `SURFACE` / `NOTAIR` = ground only, `NOTSUB` / none = both). Manual-fire weapons
  (D-gun) and shields are left out.
- **New features** (from the archive key inventory that `extract` prints):
  - the roles builder, transport, scout, commander, bomber (`aircraftbomb`), fighter (`customparams.fighter` or air-only weapons) and
    gunship (`hoverattack`);
  - build power;
  - radar / sonar / jammer radius;
  - cloak and stealth;
  - stockpile;
  - `airsightdistance` and `turnradius`;
  - BAR's own `customparams.unitgroup` tag (weapon / aa / builder / util / emp / explo).
- **Rare flags.** Standardised values are clipped to |z| <= 3. Shuriken is the only paralyzer in T1 air, and unclipped its flag was
  z = 19, which swamped everything else.
- **KNN.** For each unit:
  - its 6 nearest units;
  - its nearest unit of each other faction (the **counterpart**);
  - the 3 features that differ most.
- **Special** = no direct equivalent. Either the counterpart does not pick this unit back (not mutual), or it is far: ratio =
  distance / the group's median pairwise distance > `special_ratio` (0.6). A first try scaled by the median *counterpart* distance
  instead. Mirror units are near-identical, so that median is tiny, and it flagged Grunt <-> Pawn as 5x far.
- **No scikit-learn needed.** k-means++, silhouette, PCA and exact t-SNE are small numpy functions. It uses scikit-learn's t-SNE when
  that is installed.

## Results (fit of 2026-12-10, no range bins)

**Groups:**

| Group | Units | k | Silhouette |
|---|---|---|---|
| `t1_land` | 72 | 14 | 0.50 |
| `t1_sea` | 22 | 9 | 0.56 |
| `t1_air` | 41 | 6 | 0.71 |
| `t2_air` | 27 | 9 | 0.54 |
| `t2_land` | 92 | 14 | 0.40 |
| `t3` | 28 | 6 | 0.18 |

The fixed k values live in `weights.json` under `k`:
- **t1_land 14:** the best silhouette. AA splits into bots / vehicles / hovers, and Rocketeer + Aggravator sit with the assault bots.
- **t2_land 14:** silhouette is flat from 8 to 14, and k = 8 lumped 37 units (Fatboy, Tzar, Sumo ...) into one type.
- **t3 6:** T3 never clusters well (one-off experimentals). 6 is the most it takes without a single-unit type.

**Air (T1 and T2) separates cleanly:** transports, gunships, bombers, fighters, scouts / radar and constructors.

**Counterparts.** Mirror pairs come out mutual, for example:

| | Pairs |
|---|---|
| T1 land | Pawn <-> Grunt, Blitz <-> Incisor, Rocketeer <-> Aggravator, Stout <-> Brute, Mace <-> Thug, Crossbow <-> Trasher |
| T1 air | Stormbringer <-> Whirlwind, Falcon <-> Valiant, Blink <-> Finch, Banshee <-> Cutlass |
| T2 air | Roughneck <-> Wasp, Blizzard <-> Hailstorm, Highwind <-> Nighthawk, Oracle <-> Condor |
| T2 land | Bull <-> Tiger, Hound <-> Sheldon, Archangel <-> Manticore, Recluse <-> Termite |
| T3 | Titan <-> Juggernaut |

Herring <-> Skater is mutual but far (ratio 0.57). The user keeps it: they are the only comparable T1 boats and fill the same slot
in a sea army, used very differently, and the distance captures that.

**Special (48):**

| | Units |
|---|---|
| T1 land (3) | Shellshocker, Tick, Pounder |
| T1 air (2) | Sabre, Shuriken |
| T2 air (6) | Hornet, Abductor, Liche, Stiletto, Dragon, Skyhook |
| T2 land (24) | the factions differ most here, e.g. Fatboy, Tzar, Sharpshooter, Starlight, Jaguar, Fiend, Skuttle, Arbiter, Umbrella, Saviour |
| T3 (13) | Thor, Behemoth, Shiva, Cataphract, Lunkhead, Disperser Omni, Razorback, Karganeth, Vanguard, Catapult, the Epic Dragon / Liche / Stormbringer |

**What dropping the bins changed:**
- Shellshocker is now special: Wolverine pairs with Janus instead.
- Banshee now pairs with Cutlass, and Sabre is special.

Override either in the editor if that's wrong.

**Arbiter is special, and that's correct.** Its role-mates are Ambassador and Negotiator (starburst artillery, about 1300 range), but:
- Ambassador comes second for Arbiter: distance 8.11 vs Hound's 7.82. Stealth makes up 6.7 of that, then bot vs tank.
- Ambassador <-> Negotiator are each other's mirror anyway, so Arbiter is the odd bot-chassis one out.

Spiders in T3 (Karganeth, Vanguard) moved too: Razorback lost Karganeth, and Karganeth, Vanguard, Razorback and Catapult are special.

## The Lua side

- **Data.** `unit_types_data.lua` holds:
  - `types[id] = { name, group, arm, cor, leg }`, members cheapest first;
  - `type_of`;
  - `special`;
  - `counterpart[unit] = { arm, cor, leg }`.
- **`UT.Expand(spec)`** handles:
  - a type, giving this faction's members;
  - this faction's unit, giving itself;
  - another faction's unit, giving its counterpart, or nothing when it is special;
  - a role, through `roles.lua` and then the mapping, so the empty Armada roles table already gives `fighter_t1` -> `armfig`.
- **`RESOLVE_UNITS = true`** (macro_runtime) passes `swap._resolve = UT.Expand` to `stance_loader.Prepare`. Each stance unit becomes
  the units it resolves to, with its share split evenly between them. Each lab then builds the ones it can.

**Checks:**
- With `RESOLVE_UNITS` off, CORE_v5 in eco_sim (12 min, seed 1) gives an identical order dump before and after (10761 orders).
- With it on: 0 Lua errors.
- It stays off for the Cortex bots. CORE_v5's stances name `armflash` (the Blitz its vehicle plant builds through a tweakdef), and
  resolution would map that to `corgator`.

## Next
- Curate the types in the editor, then save `types.json` and run `python unit_types.py export`.
- Fill the `arm` table in `roles.lua`. The KNN counterparts of the Cortex roles are the starting list.
- Add a harness side flag (`bot_testing.py` writes `side=Cortex` for both teams).
- An Armada copy of CORE_v5 with `RESOLVE_UNITS = true`.
- Viewer: wheel zoom / drag pan on the map (the T2 land combat units bunch up under t-SNE).
- Known gap: `extract_unit_catalog.py` has the same path regex that skipped the commanders (`units/armcom.lua` sits directly in
  `units/`). `knowledge/unit_catalog.json` has no base commanders.
