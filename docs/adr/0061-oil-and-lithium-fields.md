# ADR 0061: Mixed fields: Ironward pumps oil and gas, Facet extracts lithium brine

**In short, for Michael:** every resource field now holds two kinds of cells side by side, dark
oil pools and white salt pans, in a chequer. Ironward's tankers take only the oil cells and Facet's
only the salt (lithium brine) cells. So both sides still fight over the same fields, and each side
gets exactly half of every field. Each cell holds twice as much as today, so a side's income from a
field is what it is today. In a mirror match (Ironward against Ironward, or Facet against Facet) the
whole field is the shared kind and the numbers are exactly today's. Facet's refinery becomes a
lithium plant, the **Salt Hall**, and its tanker a brine collector, the **Brine Runner**. The
three maps keep their fields: the chequer splits every field of theirs exactly in half.

Status: **accepted, 2026-11-29**. Michael's answers are below (relayed by the lead). He chose the
direction the same day ("Same fields, lithium", refined: "each resource area mixes oil cells and
lithium-brine cells, so both factions still fight over the same areas"). Written by the architect
on branch `claude/exit-unload-plan` (base `main` at 23ad621b). Plan:
`docs/plans/2026-11-29-production-exit-and-unload.md`, part 3 (rows P810-P822).

Number check: 0058 (`claude/s17-intro-video-plan`) and 0059 (`claude/fx-plan`) are taken on open
branches, 0060 is this plan's part 1-2 ADR, and no branch has an 0061.

## Michael's answers (2026-11-29)
1. **Names: Salt Hall** (Facet's refinery, today "Fuel Works") and **Brine Runner** (its harvester,
   today "Fuel Runner"). Name screen: done 2026-11-29 by web search, as ADR 0032 did; no hit.
   P820 writes them in.
2. **Mirror matches:** every cell becomes the shared kind at match start, at today's numbers (§2).
3. **Pattern:** the single-cell chequer (§2).
4. **Hint:** none at first. P821 stays conditional on the look gate of P817.
5. **Contested fields:** that a field can no longer be emptied to starve the enemy is OK (§3).
6. **Lithium look:** as proposed in §7. Michael sees screenshots before each art row merges.

It amends, by dated notes in P810 (the accepted texts stay):
- ADR 0017 §5 and ADR 0018 §2-§3 (one ore terrain, any harvester takes any cell): a cell has a
  kind and a harvester a kind (§1, §4).
- ADR 0023 (factions): Facet's economy is lithium brine, not fuel (§9).
- ADR 0055 §12 (the map generator's ore fields and its VERSION): fields of an even size
  with exact halves, VERSION 8 (§6; P694c, #799, took 6 and the rock pockets, #807, take 7).
- GDD "Economy", "Buildings" and "Maps" (§9).

## Context

### Where fields, amounts, regrowth and target choice live today (read on `main`)
- **Field cells are a terrain.** The terrain `ore` (symbol `o`, cost 10 for every class,
  `data/terrain/standard.tres`, `Resource_ore`). `WorldLoad._load_map` lists the cells of the first
  terrain with id `World.ORE_ID` (`game/sim/World.gd:114-115`) in ascending order in `ore_cell`
  (`game/sim/WorldLoad.gd:145-180`; `World.gd:408-410`, "an ore cell for the whole match").
  `ore_cell` is in `MAP_ARRAYS`, so in the map digest (`game/sim/WorldShape.gd:202-205`,
  `game/sim/WorldHash.gd:90-97`).
- **Amounts.**
  - `ore_amount`, one per `ore_cell` entry (`World.gd:520-521`), filled with `ore_start` at load
    (`WorldLoad.gd:558-559`) and hashed in the `ore` section (`WorldShape.gd:176-177`).
  - The rules: `ore_start = 20`, `ore_cell_max = 20`, `ore_regrow_ticks = 150`,
    `credits_per_ore = 25` (`data/rules.tres:23-26`). They are copied in `WorldLoad.gd:386-388`,
    are `RULE_SCALARS`, and are covered by `defs_hash` (`WorldShape.gd:251-253`,
    `WorldHash.gd:65-75`).
- **Regrowth:** `Harvest._regrow`, +1 per cell below `ore_cell_max` on ticks with
  `tick % ore_regrow_ticks == 0` (`game/sim/Harvest.gd:187-195`).
- **Full, half, dry** is view only: `FieldLayer.stage_of`, by thirds of `ore_cell_max`
  (`game/view/FieldLayer.gd:43-48`). The cap comes from the scenario's `RulesDef`, not the snapshot
  (`game/view/GroundLayer.gd:11`, `:266`).
- **Target choice.**
  - `Harvest._scan` picks the nearest cell with ore, ties toward the map centre, then the cross
    side (`Harvest.gd:244-275`). Its callers: SEEK's `_pick` (`Harvest.gd:223-235`), the
    auto-resume `_resume` (`Harvest.gd:290-295`) and the HARVEST Command, which gives one cell to
    every harvester of the Command (`apply_harvest`, `Harvest.gd:162-171`).
  - MINE takes from the row's `harvest_slot` (`Harvest.gd:105-114`).
  - The input mirrors the sim's test: `OrderRules.ore_within` and `near_field`
    (`game/input/OrderRules.gd:80-113`).
- **The C++ kernels touch none of it.** The kernels are FLOW, TARGETING, SEPARATION, INTEGRATE and
  FOG (`native/sim_kernels/src/bind/kernel_*.cpp`). A search of `native/sim_kernels` finds no
  ore, cargo or harvest code. ECONOMY (`Harvest.run`) is called directly from `Sim.step`
  (`game/sim/Sim.gd:96`), with no native gate. **No kernel twin is needed.**
- **Oil and gas.** Fields already have a look-only kind: `MapDef.field_kinds` (oil or gas per
  field, for example `data/maps/kestrel_flats.tres:75`), drawn by `FieldLayer` (`FieldLayer.gd:14-17`)
  and written by the generator (`game/sim/mapgen/MapFeatures.gd:113`, `:129-130`;
  `MapCheck.gd:242`). The sim ignores it.
- **Factions per player** are `ScenarioDef.factions` (`game/sim/defs/ScenarioDef.gd:20-23`), and the
  scenario path is in the replay header (`game/sim/Replay.gd:28-44`). Mirror scenarios exist:
  `data/scenarios/skirmish_*_fossil_mirror.tres` and `*_renew_mirror.tres`. A generated skirmish
  keeps the scenario as "the template of the side pairing" (`game/core/MatchSetup.gd:60-63`).
- **The AI's site choice:** `AiEconomy._orient` picks, once, the explored ore cell nearest the
  Headquarters. On relief it uses walking distance (`game/ai/AiEconomy.gd:392-442`); the refinery
  is placed toward it (`AiEconomy.gd:297-320`). The AI has no other expansion scoring, and it
  never sends HARVEST: harvesters run the sim's loop. `PlayerView.ore_cells` is the static list
  (`game/sim/PlayerView.gd:140-142`, `:309`).

### The shipped fields split exactly in half by a chequer
Every field (8-connected `o` cells) on every map a player sees has an even size. The chequer
`(col + row) % 2` splits each one exactly in half, measured on `main`:

| Map | Size | Fields (cells) | Even / odd cells per field |
| --- | --- | --- | --- |
| `kestrel_flats` | 64 x 64 | 12, 12, 16, 16, 12, 12 | 6/6, 6/6, 8/8, 8/8, 6/6, 6/6 |
| `curlew_crags` | 56 x 56 | 12, 12, 12, 8, 8, 12, 12, 12 | all exact halves |
| `heron_fords` | 60 x 60 | 16, 12, 12, 12, 12, 16 | all exact halves |
| `tutorial_basics`, `tutorial_drills` | 36 x 36, 32 x 32 | 12, 12 | 6/6 |
| `perf_bases` (a perf fixture) | 54 x 24 | 9, 9, 9, 9 | 5/4 or 4/5: **not exact** |

- The generator's default field is 3 x 3 (`game/sim/defs/MapGenPresetDef.gd:73-74`), 9 cells:
  not exact either.
- **Seat symmetry.** A half turn maps `(c, r)` to `(W-1-c, H-1-r)`, and `c + r` keeps its parity
  when `W + H` is even. A transpose keeps `c + r`. Every shipped map is even, so a cell and its
  mirror have the same kind, and both seats' fields have the same layout.

## Decision

### 1. Two harvest kinds
- `World.HarvestKind { FOSSIL = 0, LITHIUM = 1 }`: oil and gas for Ironward, lithium brine for
  Facet.
- `UnitDef.harvest_kind: int` (data): `harvester.tres` 0, `renew_tanker.tres` 1. It is copied into
  `type_harvest_kind` (`TYPE_ARRAYS`, so in `defs_hash`).
- Ids stay (§8).

### 2. A cell's kind is derived at load, not stored in the map
- **The rule.** `WorldLoad` writes `ore_kind` (a PackedByteArray, one per `ore_cell` entry) and
  `ore_mixed` (0 or 1) after `_load_map`:
  - The match's kinds are the distinct `harvest_kind`s of the harvester types in the scenario's
    listed factions' rosters.
  - **Two kinds:** `ore_mixed = 1`. A cell with `(col + row) % 2 == 0` is FOSSIL, the others
    LITHIUM.
  - **One kind** (a mirror match, answer 2), or a scenario that lists no faction
    (most unit-test Worlds): `ore_mixed = 0`, and every cell holds that kind (FOSSIL when none is
    listed). The sim ignores kinds when `ore_mixed` is 0, so a factionless test World behaves
    exactly as today whatever harvester it spawns.
- **Not hashed** (as `Buildings.facing`, ADR 0033 §1): `ore_kind` and `ore_mixed` are pure
  functions of the map's `ore_cell` (map digest), `map_cols`, the registered factions
  (`faction_ids`) and `type_harvest_kind` (both in `defs_hash`).
  - `WorldShape` lists them as derived map data with that reason. Its coverage test sees them.
  - No `STATE_FORMAT` bump; the map digest does not move.
- **Determinism.** Decided once at load from data the replay already names (the scenario path and
  `defs_hash`), so a replay and a resume derive the same kinds. No new header field.
- **The pattern: a chequer** (answer 3): exact halves on every shipped field (the
  table), mirror-proof under both symmetries on even maps, and own cells interleaved, so neither
  faction walks farther. On screen it is a diamond chequer of 64 x 32 px cells at zoom 1.

### 3. The yield doubles in a mixed match, so income per field is unchanged
- **The new data** (`data/rules.tres`, `RULE_SCALARS`):
  - `ore_mixed_percent = 200`: a cell's stock and regrowth in a mixed match, as a percent of the
    rule values;
  - `ore_regrow_units = 1`: today's +1.
- **At load**, in a mixed match, `WorldLoad` writes the effective values into the World's scalars:
  - `ore_start` 20 → 40 and `ore_cell_max` 20 → 40;
  - regrowth +1 → +2 per cell on the same ticks (`tick % 150 == 0`);
  - a data test pins that each product with the percent is a multiple of 100.
- **In a mirror match** the values are the rules' own: 20, 20, +1.
- **The arithmetic, per field of N cells:**

  | | Today (any match) | Mixed, no change | Mixed at 200 % | Mirror |
  | --- | --- | --- | --- | --- |
  | Cells a side may take | N | N/2 | N/2 | N |
  | Stock at start | 20 x 25 x N = 500N cr | 250N | 40 x 25 x N/2 = 500N | 500N |
  | Regrowth at most | N x 25 cr / 10 s = 2.5N cr/s | 1.25N | N/2 x 50 / 10 s = 2.5N | 2.5N |

  Kestrel Flats, the first seat's two safe fields (24 cells):
  - today: 12 000 credits at the start and up to 60 credits/s regrowth;
  - mixed at 200 %: 12 own cells x 1 000 = 12 000 and 12 x 5 = 60 credits/s.
- **A tanker's trip is unchanged.** It mines `credits_per_ore` (25) every `harvest_ticks_per_ore`
  (3) ticks, and capacity stays 500 and 450. A cell now fills two Ironward loads, or two Facet
  loads with 100 left. The next own cell is a diagonal step away (1.4 tiles, against 1 today).
  - Today's income is throughput-bound: two tankers draw about 50 credits/s against the safe
    fields' 60 credits/s of regrowth. So per-faction income is today's to within the trip's
    rounding.
  - The balance harness proves it in CI (P822); no session runs it.
- **What changes in play: no more denial by mining.** Today a player's tankers in a contested
  field take ore the enemy could have had. With two kinds each side mines only its own half, so
  competition for ore becomes competition for space and safety (raids on tankers and refineries
  stay). This follows from Michael's choice, and he confirmed it (answer 5).

### 4. Harvesters take only their kind
- `Harvest._scan` gains a kind argument. With `ore_mixed` 1 it skips cells of another kind; with 0
  it looks at every cell, as today. `Stat.ORE_SCANNED` still counts every cell looked at.
- `_pick`, `_resume` and the SEEK rescans pass the row's `type_harvest_kind`.
- `apply_harvest` scans once per distinct kind among the Command's harvesters, at most two. Each
  harvester takes the cell of its kind. A Command with no cell of any of its kinds within
  `harvest_pick_milli` is dropped, as today.
- MINE, RETURN and UNLOAD are unchanged.
- **Pathing, blocking and congestion:**
  - Ore cells stay passable at cost 10, so flow fields and lines do not change.
  - Two factions' tankers in one field stand on neighbouring cells 1 000 milli apart, against a
    contact distance of 900 (radius 450 each). Separation pushes as rarely as today's
    two-tankers-per-field case.
  - `harvest_reach_milli` (1 200) still covers a pushed tanker.
  - A tanker never targets the other kind's cell, so the two sides never queue for one cell.
- **Regrowth** is per cell: +`ore_regrow_units` (effective) up to the effective `ore_cell_max`.
  Full, half and dry stay per cell, by thirds of the effective cap.

### 5. What the view, the input and the AI get
- **Snapshot:** `ore_kind`, `ore_mixed` and the effective `ore_cell_max`. Fixes
  `GroundLayer.gd:266`, which would otherwise draw a mixed field's stages against 20.
- **PlayerView:** `ore_kind` beside `ore_cells`. It is static, public map data.
- **Input:** `OrderRules.ore_within` takes the selected tankers' kinds. A tap within reach of an
  own-kind cell with ore is a HARVEST. With a chequer there is always one within a tile.
- **AI:** `_orient` ranks only cells of its harvester's kind (its `AiDef.harvester_type`'s
  `type_harvest_kind`). The tie rule and the relief distance are unchanged. With a chequer the
  aim moves at most one tile. Nothing else in the AI reads ore.
- **Fog:** a cell's kind is terrain, known on sight like the field itself.

### 6. Maps and the generator
- **Fixed maps:** no edit. Every field is already exact under the chequer (the table).
  `perf_bases`' 3 x 3 fields become 4 x 3 in P812, the row that moves the perf goldens anyway.
- **The generator.**
  - The three presets set `ore_w = 4` and `ore_h = 3` in `data/mapgen/*.tres` (a transposed
    mirror is 3 x 4: still 12 cells and 6/6).
  - `MapCheck` refuses a field whose two kinds differ in count, and the draw is retried.
  - `MapGen.VERSION` 7 → 8 (`game/sim/mapgen/MapGen.gd:10`; 6 is P694c's, #799, and 7 the rock pockets', #807), because the generated maps change. If #807 has not merged when P815 lands, P815 takes the next free version and says so in its PR.
- **Impact of VERSION 8:**
  - A MapCode or saved spec of an older version is refused with `REFUSE_VERSION`, "made with another
    version of the game" (`MapGen.gd:11`, `:50-54`; `game/core/MapCode.gd:8`).
  - A replay of a generated map carries `map_version` in its header (`Replay.gd:36`) and is
    refused the same way.
  - A resume file from another `app_version` is dropped anyway (`game/core/ResumeStore.gd:6`).
  - Generated skirmishes are dormant until P698 (main's head commit, #792), so no player holds a
    code yet.
- **The look-only `field_kinds`** (oil or gas) stay. They choose how a field's FOSSIL cells are
  drawn; LITHIUM cells are always brine.
- **As built (P815, 2026-11-30).** `MapGen.VERSION` 8 (B11 and B13 ride 7, the rock pockets').
  The presets are 4 x 3; `MapCheck.kinds_balanced` counts a field's kinds through
  `WorldLoad.cell_kind` with `rules.ore_square_cells`, so the generator and the load use one rule;
  a field's 4-long side starts on an odd tile (`MapFeatures._ore`), mirror-safe under both
  symmetries (a test).
  - **Distance sums (the lead, 2026-11-30):** `D` is 0 for every start outside the span of a
    field's long side, as §2 proves. A start inside that span gives `D` = +-2 on 80 start-field
    pairs of the quality grid (57 4-wide fields with the start inside its columns, 23 3-wide with
    the start inside its rows): at most 0.17 tile per own cell, inside §2's bound of 4. Accepted;
    the test asserts 0 outside the span and `|D| <= 2` inside it.
  - **Outline ratchets (ADR 0055):** 4 x 3 fields on odd tiles fail the ore checks more often, so
    more seeds re-roll onto other landforms. Up against the rock pockets and B13: raised maps 61 to
    62, raised O4 161 to 185, raised O5 34 to 36, rock O4 72 to 79, rock O5 3 to 7, rock O3 109 to
    118 per mille. Accepted for now (the lead); they go on the follow-up that brings raised O4
    back under 161 with the outline-miss landform rule.

### 7. Art
- **Fields:** distinct cells of one field: dark oil pools (or gas crust, per `field_kinds`) beside
  white salt pans with pale blue-green brine.
  - **Pipeline:** the per-cell stage overlays stay hand SVG in `assets/art/svg/fields/`:
    `brine_full`, `brine_half`, `brine_dry`, drawn like today's oil and gas stages (`GroundAtlas`
    `FIELD_PATH`, `game/view/GroundAtlas.gd:13-17`).
  - The ground under every field cell stays the terrain kit's baked `ore` pieces
    (`assets/art/terrain/ore_*.png`, ADR 0053).
  - Each field gets a second prop, a ceramic brine intake, on its middle LITHIUM cell, beside the
    wellhead on its middle FOSSIL cell. In a mirror match only the one kind's art and prop show.
  - A later re-bake of the stages in the terrain bake is a lead option, not planned.
- **Facet's refinery becomes a lithium plant** (artgen SVG, `assets/art/models/renew/renew_refinery.tres`):
  - shallow evaporation pans in steps with white salt rims and stacks;
  - a rack of battery-cell cabinets with mint status lights;
  - a glass process hall in white ceramic and titanium;
  - the dock mouth kept at the exit cell, and ADR 0060's arm.
  - It keeps the faction's team share and KRITISK gates and the same-scene check. If Facet's
    buildings are baked later (P645-P647 after P659), this model is the input.
- **Facet's tanker becomes a brine collector** (artgen SVG, `renew_tanker.tres`, 16 directions):
  the long glass tank holds a pale, milky brine instead of a clear one. It passes the readability
  and key-band gates.
- **Ironward is unchanged** (oil and gas).
- **Legal:** salt pans, brine and battery racks are generic industry, drawn from our own models
  and SVG. No look from another game.

### 8. Names: display names change, ids stay
- **Ids that stay:** `renew_refinery`, `renew_tanker`, `harvester`, `refinery`, the terrain `ore`,
  `ore_cell`, `ore_amount` and the `harvest_*` rules. Why:
  - ids are in `type_ids` and `defs_hash`, the sheet file names and paths, every scenario,
    `AiDef.harvester_type` and about 40 test files;
  - a rename moves all of them for no player-visible gain.
- **What changes:** the `display_name` in `data/units/renew_refinery.tres:10` and
  `data/units/renew_tanker.tres:8`, and their dev-arena copies (`data/dev/arena/units/`).
  Display names are in `defs_hash` (`type_names`, `WorldShape.gd:55`), which moves.
- **"Tanker" stays the generic word** in help texts for both sides' harvesters (brine is a
  liquid).
- **Credits** stay the one resource in the HUD, the cargo bar (gold) and the result screen
  ("Credits harvested", `game/ui/ResultText.gd:42`). Nothing in shared UI says "oil" for Facet.
- **The names, chosen (answer 1).** Name screen: done 2026-11-29 by web search, as ADR 0032 did; no hit.
  - Refinery: **Salt Hall**. It belongs to Facet's "Hall" family beside the Crew Hall and the
    Motor Hall, and is short enough for the locked card's sash. ADR 0032's sash width is
    re-measured in P820.
  - Harvester: **Brine Runner**. It is the smallest change from Fuel Runner and says what it
    carries.
  - Neither is a unit or building name the architect knows from Command & Conquer, Red Alert,
    StarCraft, Warcraft, Age of Empires, Dune, Supreme Commander, Total Annihilation or Halo Wars.
    Michael's own screen decides. A hit sends P820 back to him for another name.
  - The other proposals, Brine Works, Cell Works, Brinecar and Salt Runner, are the fallbacks.

### 9. Texts to change (to Salt Hall and Brine Runner)
All of the following were found by a search of the repository:
- **`docs/GDD.md`:**
  - line 6, "harvest oil and gas";
  - lines 25-27, Facet's one line, which gains "extracts lithium brine for batteries";
  - lines 37-39, "Economy": mixed fields and the regrowth numbers;
  - line 55, the Refinery row: "Fuel Works", "Oil and gas drop-off";
  - lines 73 and 77, the Tanker row and the Fuel Runner note;
  - line 125, "Maps": "2 safe oil or gas fields";
  - line 297, "far oil fields".
- **`docs/HOW_TO_PLAY.md`:**
  - line 97, `orders-tanker-field`: "an oil or gas field";
  - line 115, `terrain-basics`;
  - line 121, `economy-oil-field`;
  - line 213, `factions-sides`;
  - line 263, `later-gas-fields`;
  - a new row for the salt pans, and one for "your tankers take only your side's cells".
- **`data/help/how_to_play.tres`:** lines 382-383, 455, 471-473, 479 and 893.
  - Line 479 says every tanker shows its bar "yours and the enemy's". That is already stale against
    UF1 (`HOW_TO_PLAY.md:122`, `TankerCargo.gd:13`). P820 rewrites it to match UF1: only your own selected tanker shows its bar (ADR 0060 answer 6).
- **The tutorial** (`data/tutorial/text_en.tres:95`): "tap the oil field". Basics plays Ironward
  (its scenario spawns `refinery`, `data/scenarios/tutorial_basics.tres:11,29`), so the line stays
  true. Only a Facet lesson would need new words; none exists.
- **The deploy tip** (`game/ui/menu/DeployCardText.gd:22`, "tanker") stays.
- **The tagline** (`game/ui/menu/MainMenuText.gd:36`, "Oil and gas against wind and sun") and
  Ironward's pitch (`game/ui/menu/MapSelectText.gd:41`) stay true.
- **Missions (ADR 0056, `data/missions/text_en.tres`):**
  - The Ironward lines that name oil (`docs/adr/0056-missions.md:770`, `:773`; `text_en.tres:40`)
    stay true.
  - Facet's chapter names no fuel or oil (`0056-missions.md:777-788`). No mission content is on
    `main` yet (`data/missions/` has `catalog.tres` and `text_en.tres` only). The mission rows that
    build maps must keep fields even (§6); a note goes in the missions plan.
- **Trophies (ADR 0054):** `harvested` is a credits stat (`docs/adr/0054-trophies-and-career-stats.md:113`,
  `game/meta/MatchSummary.gd:116`). No text change.
- **Credits and licences:** `assets/CREDITS.md` names the field SVGs (lines 21-23) and the Facet
  models by id (line 28). The new brine SVGs get rows; nothing else names the old names. The
  Licences screen names no asset.
- **Art docs and tests that pin the names:**
  - `assets/art/STYLE.md` (lines 54, 61, 837, 1445, 1481-1487, 2591, 2622 and the history
    tables);
  - `game/view/art_gallery.gd:67`;
  - `tests/art/test_art_gallery_units.gd:27`, `tests/art/test_renew_buildings.gd:32`,
    `tests/art/test_unit_models.gd:27`;
  - `tests/sim/test_defs_roster_renew.gd:168`, `:228`.
- **Accepted ADRs** (0023, 0032) keep their text; ADR 0032's sash rule is re-measured for the new
  names.

### 10. Tests and pins
- **P811 (derive, no behaviour):**
  - every shipped map's fields are exact halves;
  - the chequer is invariant under each map's symmetry;
  - mirror and factionless rules;
  - `ore_kind` is in no hash list (scrambling it leaves `state_hash` equal);
  - `defs_hash` moves only through `harvest_kind`;
  - no state golden moves;
  - about 5 mutants.
- **P812 (behaviour), the goldens that move under the next free exception (31 on `main`):**
  - **What it proves:**
    - a harvester never takes another kind's cell in SEEK, resume, HARVEST or a rescan;
    - the effective values are 40, 40 and +2 in a mixed match and 20, 20 and +1 in a mirror;
    - per field, the own-kind stock and regrowth equal today's whole-field values;
    - two runs give the same hash;
    - a seat swap (`*_mirrored` scenarios) gives mirrored totals;
    - a mirror scenario's trajectory is unchanged.
  - **Pins that move:** every scenario with two factions' rosters, harvesters and ore. On `main`
    that is at least:
    - the `perf_bases` goldens (with its fields reshaped);
    - the seed-43 and cross smoke pins;
    - `tests/ui/tutorial/test_guide_view_only.gd`'s `GOLDEN_HASH` (Basics lists both factions,
      `tutorial_basics.tres:8-9`);
    - the resume and replay fixtures that pin a cross match.
  - The row lists every pin it moves in the PR body.
  - About 10 mutants: the kind skip removed, the parity changed to `col`, `ore_mixed` forced to 1
    or 0, the percent applied to one value only, the regrowth left at +1, `apply_harvest` with one
    scan.
- **P815 (generator):** the version digest test re-pinned for VERSION 8, and the fairness check
  over the digest seeds.
- **With ADR 0060's drive-out.** Its P791 bumps `STATE_FORMAT` (9, or 10 after ADR 0056's P701; two row columns), and its
  P791 and P796 re-pin under exceptions 10 and 32. P811 and P812 add no hashed state; P812's
  trajectory re-pin stays exception 31. Whichever of P812 and P796 merges second re-pins on top of
  the first, with the combined tree verified once before the push.

## Consequences
- Both sides keep fighting over the same fields, and every field is fair by construction.
- Income per side per field is today's, in cross and mirror matches alike. The balance harness
  confirms it in CI.
- Contested fields change character: no denial by mining. Raids remain.
- The sim gains one data field, one derived array, two rule ints and a kind test in one scan. The
  hash layout stays; goldens with cross harvesting move once.
- Facet's identity is consistent: green energy, lithium for batteries.
- A field reads as a chequer of black and white. A player must learn that their side takes one
  colour (help text and tutorial line; P821's hint only if the look gate asks for it, answer 4).
- Generated map codes of version 5 stop working (none are in players' hands yet).

## Alternatives considered
- **Reflavour only** (Michael's first pick, replaced the same day): the same cells, Facet's art
  says lithium. No rule change, but Michael wants both kinds side by side.
- **Halves** (each field split into an oil half and a salt half): readable, but the half nearer a
  seat favours one side, and 3-wide fields do not split evenly. Rejected.
- **Stripes by column or row:** a half turn flips their parity on even maps, and 3-wide fields
  split 2:1. Rejected.
- **A second terrain `brine` in the map rows:** the kinds would be authored, but every map's rows,
  the terrain set's indexes and the map digest would change. The chequer gives the same result
  derived. Kept as the fallback if Michael wants hand-placed patterns.
- **Double the cells per field** instead of the yield: more area, more walking, and map rewrites.
  Rejected.
- **Double `credits_per_ore`:** a tanker would fill in half the time, so income would rise.
  Rejected.
- **Mirror matches mixed like any other** (half of every field dead): income halves once stock
  runs low. Rejected (answer 2).
- **Mirror matches mixed, with the dead half given to the second player's "other" kind:** unfair
  if both sides are one faction. Rejected.
- **Hashing `ore_kind`:** a `STATE_FORMAT` bump and every golden moved, for an array that the
  hashed inputs already determine. Rejected.

## Questions for Michael
All answered on 2026-11-29 (above). The names were screened on 2026-11-29 (web search, no hit; plan, Still open). The look gates remain.
