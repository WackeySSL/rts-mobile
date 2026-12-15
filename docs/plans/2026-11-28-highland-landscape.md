# Plan: playable high ground, a natural landscape and a skirmish map generator

Date: 2026-11-28. Author: architect. Row P680 is on branch `claude/p680-highland-plan` (base
`main` at 05c900a4). Rows P680-P699.

Decisions:
- `docs/adr/0055-highland-landscape.md`, **accepted 2026-11-28**. Michael answered its 16
  questions (below, "Decisions for Michael") with "Ja til alle": every answer is A, the
  recommended one. The answers are recorded in the ADR.
- It amends ADR 0053 §7 (A1, A4, A5, A7-A10 change or are extended; A2, A3, A6, A11 hold), ADR
  0008 §1 (the `heights` layer), ADR 0007 (`STATE_FORMAT` 8), ADR 0042 (the map spec in the
  resume), and, if question 7 is A, ADR 0033 (the facing rule under the transpose). The GDD's
  "Maps (MVP)" is rewritten in P699.

Michael's words (2026-11-28, through the lead, translated from Danish):
1. Rock must not look like man-made walls; natural landforms, for example a whole corner raised,
   or water right up against a cliff edge.
2. "B, so we don't have to redo the map landscape again afterwards. There must be ramps up to
   the raised map landscape."
3. "The landscape must also have bridges and trees and small abandoned houses."
4. Still in force: ADR 0053 §7 option C and silhouette look B (`claude/p656d3-silhouettes`,
   744d5d70).
5. 13:35Z: "We need more than 3 maps. It would be best with a generator that just generates maps,
   so we have no fixed maps. That way the game feels new every time you play it. Fixed maps are
   only for when we build mission maps."

## Goal
Skirmish matches are played on a new, natural landscape every time: plateaus with ramps, cliffs
into water, rivers with bridges and fords, woods and abandoned hamlets, made by a deterministic
generator from a map seed. High ground is playable and gives a readable advantage: it sees down,
and low ground does not see up without a spotter. The tutorials, the perf fixtures and future
missions keep fixed maps. 150 units at 60 fps on the 2021 phone still hold.

Scope pushback: this is about 25 PRs before launch. The plan keeps the first version small on
purpose: two levels, no new Command, no new combat number, no destructible terrain, no ore on
high ground, no garrisons, no screen redesign. Each of those is a later row if Michael asks.

## Affected modules
| Area | Files | Rows |
| --- | --- | --- |
| Sim map data | `game/sim/defs/MapDef.gd` (`heights`, `relief`, `symmetry`), new `game/sim/MapRelief.gd` (pure validation and the cliff derivation), `WorldLoad.gd` (`height`, cliff cost, `set_terrain`), `World.gd` / `WorldShape.gd` (`height` in `MAP_ARRAYS`, `map_symmetry` unhashed, `STATE_FORMAT` 8), `data/terrain/standard.tres` (`bridge` `=`, `house` `H`), `data/rules.tres` (`ramp_clearance_tiles`) | P681 |
| Placement | `Placement.gd`, `PlacementInput.gd` (ramp clearance) | P681 |
| Vision | `FogGrid.gd` (`stamp`, a per-mask flies byte), `FogUpdate.gd` (comment), `native/sim_kernels/src/core/fog.cpp`, `bind/kernel_fog.cpp`, `bind/world_access.h` (`height` in the checked table) | P682 |
| AI | `PlayerView.gd` (relief facts, ground distance, symmetry), `AiEconomy.gd`, `AiArmy.gd`, `AiUnseen.gd`, `AiIntel.gd` (scout), `AiMemory.gd` (mirror by symmetry) | P683, P684, P697 |
| View | new `game/view/Relief.gd` (lift, sort pad, ramp axes, `ground_at` helpers); `WallLayer.gd`, `WallKit.gd`, `WallCover.gd` (relief pieces, mask, taps), `IsoAtlas.gd` (relief band), `WorldSort.gd`, `UnitLayer.gd`, `BuildingLayer.gd`, `HealthBarLayer.gd`, `ProjectileLayer.gd`, `EffectsLayer.gd`, `DecalLayer.gd`, `AirLayer.gd`, `GhostMemoryLayer.gd`, `GhostLayer.gd`, `GroundLayer.gd` / `TerrainKit.gd` (bridge decks, foam), `TerrainPalette.gd`, `MinimapImage.gd`, `MapView.gd`, `MapPreview.gd`; `game/input/PlayerController.gd` (taps, placement); `MatchSnapshot.gd` (`height`) | P685-P687, P689b, P690 |
| Art | `tools/prerender` relief builders, `assets/art/terrain/kit.tres` and looks, `assets/art/models/terrain/*` (reserved), `assets/CREDITS.md`, `assets/art/STYLE.md` | P688, P689a |
| Maps | new `data/maps/highland_showcase.tres` and its scenarios, `scenes/dev/` route; `perf_bases` relief | P691, P692 |
| Generator | new `game/sim/mapgen/` (`MapGen.gd`, `MapSpec.gd`, `MapNoise.gd`, `MapLandforms.gd`, `MapFeatures.gd`, `MapCheck.gd`), new `game/sim/defs/MapGenPresetDef.gd`, `data/mapgen/*.tres` | P693a, P693b, P694 |
| Core and meta | `MatchSetup.gd` (map spec), `MatchRunner.gd` (generate before `from_scenario`), new `game/core/MapCode.gd`, `Replay.gd` (`FORMAT` 4), `ResumeData.gd`, `data/scenarios/skirmish_generated*.tres` (templates), `data/maps/catalog.tres`, `MapCatalog.gd` | P695 |
| UI (minimum) | `game/ui/menu/MapSelect.gd`, `DeployCard.gd`, `menu_flow_service.gd` | P698 |
| Tests and CI | `tests/sim/mapgen/*`, `tests/sim/test_map_fairness.gd`, `test_seat_symmetry.gd`, `tests/ai/test_seat_placement.gd`, `tests/smoke/smoke_run.gd`, `scripts/run-sim-smoke.sh` (flags kept), `.github/workflows/balance.yml` | P684, P696, P697 |
| Docs | `docs/HOW_TO_PLAY.md`, `docs/GDD.md`, `docs/ROADMAP.md`, ADR notes | per row, P699 |

## Command and data changes
- **No new Command.** Moves, attacks and placements work on relief as they are.
- `MapDef`: `heights` (`0`, `1`, `r`), `relief` (view only), `symmetry` (`half_turn`,
  `transpose`). An empty `heights` is all low, so no existing map file changes.
- `World.height` (`LOW` 0, `RAMP` 1, `HIGH` 2, `CLIFF` 3) in `MAP_ARRAYS`; `World.map_symmetry`
  unhashed. `STATE_FORMAT` 8.
- `data/terrain/standard.tres`: `bridge` (`=`, 10/10/10, not buildable) and `house` (`H`,
  0/0/0, not buildable) appended. Scrub keeps its id and rule; its text becomes "woods".
- `data/rules.tres`: `ramp_clearance_tiles` 1; the map rule ints `ramp_width_min` 2,
  `ramp_width_max` 4, `ramp_length_max` 2 (RulesDef defaults equal the file).
- `data/mapgen/kestrel_flats.tres`, `map_2.tres`, `map_3.tres` (`MapGenPresetDef`): every
  generator number (sizes, noise spacing and thresholds, feature counts, ramp counts, ore field
  counts and yields, safe distance, build space, `attempts_max`).
- `Replay.FORMAT` 4 (the map spec), the resume file's setup dictionary gains the spec (its own
  version moves), `MatchSetup.map_spec`.
- `data/maps/catalog.tres`: the three entries become landscape types with the same ids;
  `data/meta/trophies.tres` text only.
- **Exceptions:** 27 (P681: every golden moves, the map layout), 28 (P692: `bases_golden_hex`, a
  plateau in `perf_bases`). Next free after this plan: 29.

## Test plan (what is proven headless)
- **Relief data (P681):** `MapRelief.validate` rule by rule on crafted grids (sizes, characters,
  terrain on high cells, ramp rectangles and axes, reachable plateaus, the diagonal pinch, ring 1
  of starts and ore); the cliff derivation (a high cell next to a low one, a ramp is not low);
  `move_cost` 0 on cliffs for all ground classes and open for AIR; `set_terrain` on a cliff keeps
  0; a unit ordered across a plateau goes through the ramp (both implementations, `sim_impls.gd`,
  which shows that the kernels need no change); placement refuses ramp cells and their clearance
  and accepts a plateau top; the re-pin under exception 27 with every golden listed.
- **Vision (P682):** under both implementations: a low viewer does not stamp high or cliff
  cells; a ramp, high or flying viewer does; stamp and unstamp are symmetric (counts back to 0
  after a walk up and down and after a death); a spotter lets a low unit acquire a high target;
  the FOG lockstep test over 900 ticks on a relief map and once on non-default rules; crafted
  edge cases (a viewer on the map edge, a mask crossing a ramp); every golden unchanged (flat
  maps); the sanitizer job; about 10 mutants.
- **AI (P683, P684, P697):** crafted relief: the wave stages at the ramp foot and climbs as one
  group; fire from an unseen high cell sends the group up the ramp; ore ranked by ground
  distance; the scout visits each ramp top; no map id in `game/ai` (grep test). Transpose maps:
  every AI building of player 2 is the transpose of one of player 1's in 3000 ticks; facing ties.
  Generated seeds: 30 seeds per type, Normal against Normal, 6000 ticks: no stall, both sides
  expand.
- **View (P685-P687, P689b, P690):** lift on every height and along each ramp direction; the
  sort brute force on crafted relief and on 20 quality-suite maps (each lifted rig after every top
  it overlaps, before every low object that overlaps it from in front, 4 samples a px); the relief
  piece tables (every mask, ramps in four directions, cheeks); one row node per diagonal; every
  relief sprite a `PAGE_SORTED` region with no material; the fog states and write bounds; lifted
  shadows and rings in the sorted world; decal strips; silhouettes only for low rigs; `ground_at`
  on tops, ramps, cliffs and flat ground; the placement ghost lifted; air shadows on high ground;
  no node made after warm-up over 300 frames; the relief sprite count per map; the page pin (band
  at most 640 rows); the minimap tones.
- **Generator (P693a, P693b, P694, P695, P696):** the noise and smoothing on fixed seeds (pinned
  digests); exact symmetry for both symmetries; per-version digests of 10 seeds per type and
  size; **the quality suite**: 200 seeds per type and size, each valid by `MapCheck`, exactly
  symmetric, with no 1-cell line, single-cell hole, diagonal pinch or square ring, 0 kit
  fallbacks, under the cell-visit budget, re-rolls under a pinned bound, and the fallback recipe
  valid for every seed it is forced on; the map code round-trips and refuses another version or
  a bad check character; a replay and a resume of a generated match reproduce the final hash;
  `MapSpec` in the resume dictionary; the catalog's ids unchanged and the trophies' keys
  unchanged.
- **Not headless:** the look (Michael's gates), the shader render test (CI), the frame time and
  `mapgen_ms` (CI's perf report and the phone card), the balance (GitHub Actions only).

## Rows
Production lines exclude tests and fixtures (CLAUDE.md). A row over ~400 splits as named.
"Gate" is Michael's look gate on the phone preview unless it says lead.

| Row | Owner | Depends | Scope | Tests | HOW_TO_PLAY | Prod lines | Gate |
| --- | --- | --- | --- | --- | --- | --- | --- |
| P680 | architect | none | This plan and ADR 0055, accepted 2026-11-28 (Michael: all A); the ROADMAP row of answer 16 | none (docs) | none | 0 | 1 docs lens |
| P681 | gameplay-dev | P680 accepted | **Relief in the sim data**: `MapDef.heights`, `relief`, `symmetry`; `MapRelief.gd` (validation, cliff derivation, ramp axes); `World.height` in `MAP_ARRAYS`, `map_symmetry` unhashed, `STATE_FORMAT` 8; `WorldLoad` (height, cliff cost 0 on ground classes, `set_terrain` keeps cliffs); terrains `bridge` and `house`; `ramp_clearance_tiles` and the ramp rule ints; `Placement` ramp clearance; re-pin under **exception 27** | see Test plan, relief data; mutants | none (P698) | ~260 | none |
| P681b | gameplay-dev | P681 (merged) | **Wide and corner ramps in the sim rules** (ADR 0055 amendment R1-R3): `MapRelief.ramps` classifies straight and corner (L) components, `RAMP_STRIDE` 7 (`shape`, `depth`), `CORNER_NW`..`CORNER_SW` 4-7 and the arm helper; the five corner checks in `_ramp_problems`; `ramp_width_max` 8 and the new `ramp_corner_depth_min` 2 (`RulesDef`, `data/rules.tres`, World rule scalar, `RULE_SCALARS`; `defs_hash` moves, no golden) | each orientation accepted; every refusal (concave notch, unequal depth, a bare 2 x 2, a T, a 1-deep corner, a cliff at T, an arm of 2 or 9); the cliff bytes round a corner; 8 wide accepted, 9 refused; a unit through a corner ramp under both implementations (`sim_impls.gd`); clearance round a corner; goldens unchanged; about 10 mutants | none (P698) | ~120 | none |
| P682 | gameplay-dev | P681 | **The sight rule** (ADR 0055 §4) in `FogGrid.stamp` and `core/fog.cpp` with `kernel_fog.cpp`, `world_access.h`; the per-mask flies byte | see Test plan, vision; lockstep; sanitizer; mutants | none (P698) | ~90 GD + ~70 C++ | none |
| P683 | ai-dev | P682, P681b | **AI relief awareness**: `PlayerView` relief facts (height copy, ramps as mouths: one per straight ramp, three per corner, ADR 0055 amendment R7; plateau ids, ground distance from the HQ); economy by ground distance; army staging at the nearest mouth and the group climb; `AiUnseen` up the ramp; the scout's ramp tops; the no-map-id grep test | AI crafted relief (with an 8-wide and a corner ramp) | none | ~320 | none |
| P684 | ai-dev + gameplay-dev | P681 (beside P683); only if question 7 is A | **Transpose symmetry**: `AiMemory.mirror` and `AiEconomy`'s frame by `PlayerView.map_symmetry` (a reflected frame); `test_map_fairness`, `test_seat_symmetry`, `test_seat_placement` check each map's own symmetry; ADR 0033's facing tie rule checked on transpose maps (changed only if a test shows bias; a golden move is a named re-pin) | AI transpose tests; existing half-turn tests unchanged | none | ~150 | none |
| P685 | gameplay-dev | P681, P656d3 merged | **View relief model**: `Relief.gd` (lift, sort pad, ramp axes from the snapshot), `MatchSnapshot.height`, `WallCover.ground_at` for tops, ramps and cliffs, the raised mask (rock, high, cliff) | lift, `ground_at`, mask | none | ~200 | none |
| P685b | gameplay-dev | P685, P681b | **View lift and taps on corner ramps** (amendment R4): `Relief.ramp_index` (per cell, once per match) behind `ramp_at`; the corner lift with an integer `isqrt`; corner taps (the arms' closed form, the cone on the constant-screen-x line); `MapRelief.RAMP_STRIDE` 7 read through | lift pins (0 / 6 / 20 / 32 at D = 2000) for n, e, s, w; equal lift on both sides of every shared edge (9 points each); screen y strictly increasing on constant-x lines; tap round trip within 1 milli-tile on every corner cell; 8-wide lift and taps | none | ~150 | none |
| P686 | gameplay-dev | P685, P688 (fixture pieces until it lands) | **Relief pieces in the sorted world**: `WallLayer`/`WallKit` draw tops, cliff faces and crests and outcrops in the A4 row nodes; A6 states for all; `IsoAtlas` relief band, **packed tallest-first** (height descending, then key; amendment R5); `MapDef.relief` opt-in; the standard look's relief as every look's fallback; `walls_sandbox` gets a plateau and a cliff into water. Ramps are P686b (split taken now) | piece tables, row nodes, fog states, page pin, sprite count | none | ~300 | lead (sandbox) |
| P686b | gameplay-dev | P686, P685b, P688c (fixture pieces until it lands) | **Ramps in the sorted world** (amendment R6): straight ramps in four directions at any width (P688's keys, cheeks at the ends), corner pieces by part, arm cells by their arm, the counted fallback for a missing piece; `walls_sandbox` gets ramps in four directions, a 2-wide and an 8-wide ramp and the corners n, e, w and s | ramp piece tables (every direction, span, cheek; every corner part), fallback count 0 on the sandbox and 1 per cell on a crafted corner of depth 3, fog states, page pin | none | ~200 | lead (sandbox) |
| P687 | gameplay-dev | P686 | **Lifted objects**: `UnitLayer`, `BuildingLayer`, bars, `GhostMemoryLayer` and `GhostLayer` lift and sort pad; shadows and rings of lifted rigs in the sorted world (ring art on `PAGE_SORTED`); silhouettes off for lifted rigs; `PlayerController` taps and placement through `ground_at`, the ghost lifted. **P687b** (split taken now): projectiles and effects (interpolated lift), decal strips, `AirLayer` shadows on high ground | the sort brute force (its crafted relief with a corner and an 8-wide ramp), taps, ghost, no allocation per frame | none | ~300 + P687b ~200 | lead (sandbox) |
| P687d | gameplay-dev | P687c, P692 | **Lifted shadows on `PAGE_SORTED`** (built 2026-12-08, ADR 0055 P687d notes): a sorted-page copy `IsoAtlas.SORTED_SHADOW` of the ground rigs' shadows (vehicles and squads, not buildings or flyers) at part factor 0.375 in 8 directions, trimmed to its drawn box, baked only when the build has a band (relief maps); a lifted rig draws it (`RigShadow`), a low rig keeps the unsorted shadow. Measured on today's tree: the cross page is 2978 frame rows, 3314 with the 468-row band; the copy takes it to 3422 (0.5 x 8 gave 3499, and 3534 on the crags look and 3582 on the every-sheet mission class, too near or over the 3544 effective budget). Draw calls: the showcase at match start lifts no rig shadow (gain 0); each lifted rig saves about 2 calls | `test_page_classes` pins the relief pages (cross 3422, Derrick 3448, Lumen 3367) under the budget; `test_lifted_objects`: the lifted rig's one sorted texture, 8 directions, back to the unsorted shadow on low ground; flat maps unchanged | none | ~120 | lead |
| P687e | gameplay-dev | P687d, row 98 | **Lifted buildings' shadows on `PAGE_SORTED`** (built 2026-12-08, ADR 0055 P687e notes; Michael's choice: one soft blob per footprint): a relief build adds three blobs (footprints 1, 2, 3) to `PAGE_SORTED` at 0.375, each the mean of that footprint's building shadows (`ShadowBlob`); a lifted building's shadow shows its footprint's blob, a low one keeps its own, flat maps are unchanged. Draw calls on the showcase frame 37 → 25 with six lifted buildings. Pages: cross 3239, Derrick 3126, Lumen 3194; kit rooms 773, 886, 818 and mission cross 698, all over P744's 532 | `test_lifted_objects`: the lifted building's blob on the sorted page, the low building's own shadow, no blob without a band; `test_shadow_blob`; `test_page_classes` and `test_mission_only_sheets` pins | none | ~180 | lead |
| P688 | art-director | P680 accepted (beside P681-P687) | **The relief kit**: crests per top terrain, faces (P656d4's rock), foam foot, ramps in four directions with cheeks, for the standard look (heron and crags in P688b, which may follow P698 since the standard look is the fallback); `kit.tres`; CREDITS; STYLE.md; same-scene sheet with units on and below a plateau | kit completeness, sizes, key band 0, light order, the manifest, the kit at most 5 MB | none | ~150 tools + art | **Michael** (sheet next to P653's) |
| P688c | art-director | P688 (beside P681b, P685b) | **Corner ramp art** (amendment R5): `rock/ramp_corner/<climb>_<part>` for n, e, w, s (outer, inner, two sides; 16 pieces) on R4's exact surface; the straight ramp pieces re-baked trackless and to Michael's look note (ramp earth darker than both levels, edges at a ramp in the slope's earth colour, R5); kit, CREDITS, STYLE.md; sheet with a 2-wide and an 8-wide ramp and the four corners with units | as P688, plus every corner key, the canvas and origin pins, `band_rows` tallest-first pinned at most 768 (P689b's cap) | none | ~60 tools + art | **Michael** (sheet next to P688's) |
| P689a | art-director | P688 | **Props art**: trees (4-6), abandoned houses (4), bridge decks and piers per axis, through `tools/prerender` | as P688 | none | ~100 tools + art | **Michael** (sheet) |
| P689b | gameplay-dev | P686, P689a | **Props in the view**: trees on woods cells and houses as sorted props (lifted on high ground, A6 states), bridge decks in the ground layer (`TerrainKit` piece choice by axis), foam on water at a cliff foot | piece choice, props per cell by hash, write bounds | none (P698) | ~250 | lead (sandbox) |
| P690 | gameplay-dev | P681 (beside P685) | **Minimap and preview**: `TerrainPalette` tones for high ground, cliffs, bridges and houses; `MinimapImage`, `MapView`, `MapPreview` read `height` | image pins on a crafted relief map | none | ~100 | none |
| P691 | gameplay-dev + art-director | P682, P686b, P687b, P689b, P690 (P684 if transpose) | **The showcase map**: `data/maps/highland_showcase.tres` (about 56 x 56, the chosen symmetry, every feature: a raised corner, a central plateau with two ramps (one a corner n, one 8 wide), a ridge, a cliff into a lake, a river with mirrored bridges and a ford, woods, two hamlets), its cross and mirrored scenarios, a dev route; the fairness test entry; authored to P694c's outline rules (its entry in P694d's `test_map_outlines.gd`, added by whichever of the two merges second); **`walls_enabled` on in `scenes/main.tscn`** (relief only where `MapDef.relief` is on) | map validity, symmetry, reachability, fairness; walls on and relief only on opt-in maps | none (P698) | ~60 + map data | **Michael** (phone, both orientations, zoom 0.75-2.0) |
| P692 | gameplay-dev | P687b, P688 | **Perf on relief**: `perf_bases` gets a plateau, a ramp and woods (`relief` on), re-pin `bases_golden_hex` under **exception 28**; `PerfBases` constants re-checked (expected unchanged, 18 / 19 / 25); `mapgen_ms` and the relief sprite count in the perf report | `test_perf_bases.gd`, the pin | none | ~80 | **Michael** (phone perf card on the showcase and perf scene) |
| P693a | gameplay-dev | P681 (beside P682-P692) | **Generator core**: `MapSpec` (version, map seed, type, size, players), `MapGen.VERSION`, `MapGenPresetDef` and the three preset files, `MapNoise` (integer value noise, smoothing, opening and closing), the symmetric writer for both symmetries, the cell-visit counter; no features yet | noise digests, symmetry, budget | none | ~300 | none |
| P693b | gameplay-dev | P693a, P681b | **Landforms**: plateaus and raised corners, ridges, lakes and coasts with cliffs into water, rivers along the axis; heights and ramps placed by the relief rules, with the ramp mix of amendment R8 (the preset fields, narrow and wide bands, corner wraps, the class-0-first site order). If over ~400, the ramp placement becomes P693c | landform digests, `MapRelief.validate` green on 200 seeds; preset ramp bounds inside the rules; ramp shares per type with class 0 above class 1 | none | ~380 | none |
| P694 | gameplay-dev | P693b, P682 | **Features and validation**: starts with build space, ore fields (safe and contested, equal by ground distance), bridges and fords, woods clusters, hamlets, road decor; `MapCheck` (reachability, pockets filled or failed, ore balance, build space, ring 1, symmetry); deterministic re-roll and the fallback recipe | the quality suite (first half: validity, symmetry, shape rules) | none | ~380 | none |
| P694c | gameplay-dev | P694 (merged), the budget-out fix (amendment below, "Cost") | **Natural outlines** (ADR 0055 amendment "natural outlines", O1-O6): new `game/sim/mapgen/MapOutline.gd` (the 37-pattern edge class, the boundary list, corner rounding, straight-run and staircase breaks as 2-cell notches and bumps chosen by the noise field, the connectivity guard, repair, misses), run on water and on raised ground after the ramps with the ramp frames kept; a rock pocket cell outside the 37 patterns becomes water when it touches water; `corner_raise` becomes a noise-wobbled quarter disc (`corner_wobble`); new `MapOutlineDef` with `data/mapgen/outline.tres` (11 numbers), referenced by the three presets; `Result.kept` and `Result.outline_misses`; `MapGen.VERSION` 5. If over ~400, the pocket repair becomes P694c2 | `tests/sim/mapgen/test_mapgen_outline.gd` and `tests/view/test_edge_classes.gd` (amendment below, "Tests"); version, digest and visit re-pins (no World golden); about 10 mutants | none | ~380 | none (Michael judges it in P698) |
| P694d | gameplay-dev | P694c | **Player-facing fixed maps to the outline rules**: `tutorial_basics` and `tutorial_drills` reshaped (natural rock outcrops and ponds; ore fields stay blocks), every tutorial anchor and target tile still valid; `tests/sim/test_map_outlines.gd` checks each fixed map players see against `outline.tres` (the showcase once P691 lands, mission maps as they land) and lists the exempt fixtures with their reason; re-pin under **exception 30**: `test_guide_view_only.gd` (`GOLDEN_HASH`, `GOLDEN_TICKS`, both orientations, and `GOLDEN_COMMAND_WORDS` if it moves) and the `tutorial_basics` entry of `test_relief_flat_maps.gd`'s `REST`; `test_wall_maps.gd` counts | the outline test; the tutorial suites; the re-pins named in the PR | none (no rule or control changes) | ~0 + map data | lead (phone preview: Basics and the Air drill, both orientations) |
| 154 | gameplay-dev | P694c, P696 (b) | **Pockets and the edge count** (sweep finding: 65-94 % of maps had ground-edge kit fallbacks, 98 % of them rock made by `MapCheck`'s pocket fill, not by the outline pass): new `game/sim/mapgen/MapPockets.gd`. Each pocket (a connected group of walkable cells no start reaches, 8-connected, with its mirror) is decided once and takes the first that fits: (1) **plateau** when it touches one 4-wise and raising makes no plateau top, no corner touch and keeps the raised outline in the 37 patterns; (2) **woods** when it touches woods and the class is tracked (woods shut tracked units only), going over the woods quota (`grow_woods_permille_max`) is fine, no connectivity re-check since a fill never changes what anything else reaches; (3) **water** when it touches water and the shore stays exact (`_clean`); (4) **rock**, the last resort, which also takes the houses and trees it shuts in. 1 to 3 never cover a start, ore or a keep-clear cell (`MapOutline.keep_clear`) and only a pocket of at most `pocket_cells_max` cells (new `outline.tres` number); a pocket with ore or a start still fails the map. **B:** `repair_pockets` also turns a rock cell between water and land (exact pattern, but the kit has rock edges toward grass, sand and woods only) into water, alone or with a rock neighbour. **C:** `Result.outline_misses` is now the ground edge count the kit counter reports (both halves; rock that only meets water exempt; an exact pattern without a rock piece counts); the pass's own water and raised misses moved to `Result.pass_misses`. `MapGen.VERSION` 12 | `tests/sim/mapgen/test_mapgen_pockets.gd`; re-pins of the digests, the kit sample count, visits and the version digest | none | ~330 | none |
| 155 | gameplay-dev | 154 | **Pocket rim and the edge count, second round** (diagnosis of the 154 leftovers: 39 % pockets refused near a ramp frame, 25 % rock left by B's water cut, 23 % pockets beside a plateau the raise refused, 8 % big valleys): the pocket guard keeps ramp frames at reach 1 (starts and ore stay at 2; the `_grow` keep is unchanged); B floods rock by a lake only when the rock left is no worse (`MapPockets.bad_rock_around`); the plateau option may make plateau tops when each joins, through new tops, an old top whose group already has a ramp (`MapRelief` asks every group of tops for one), and a pocket that cannot rise whole (or is over `raise_cells_max`) raises its rim (the cells beside the plateau) and keeps the inside rock; water may cover a pocket that holds a bridge; a tree on a cell that rises goes. Visits: the second pocket fill is skipped when the repair wrote nothing, and `count_misses` runs once on the final map. `MapGen.VERSION` 13. **Gameplay note (Michael sees the shapes at P698):** low pockets no unit could reach can now become high ground, so plateau tops grow a little. A walled-in low pocket of at most `raise_cells_max` = 40 cells (counting both mirror halves) may rise whole to plateau; a bigger one rises only along its rim; the new tops must join a ramped top; a raised cell loses its tree. Measured over seeds 1-200 per type and size with cap 40 (added HIGH cells per map = cells HIGH after the pocket fill that were not before; without the cap the mean was 19-62 and the largest map gained 534). Per type and size, as added mean / added max / ground fallbacks: kestrel_flats 48: 10.4 / 80 / 273; 56: 12.1 / 72 / 202; 64: 17.2 / 107 / 166; map_2 48: 10.3 / 82 / 584; 56: 16.5 / 146 / 695; 64: 25.6 / 164 / 831; map_3 48: 9.8 / 140 / 430; 56: 13.4 / 100 / 496; 64: 17.8 / 114 / 598. The max is a one-cell band along a long plateau edge (about half per mirror side), not a basin turned to plateau (lead, 2026-12-10). Totals: 4,275 ground fallbacks at cap 40, against 5,708 at row 154 (-25 %). They are cliffs and tops beside the old plateau, never a ramp or a frame. **Not done on purpose (a1):** a pocket over `pocket_cells_max` (a whole low valley no start reaches) stays ragged rock, about 8 % of the cells that remain | `tests/sim/mapgen/test_mapgen_pocket_rim.gd`; re-pins of the digests, the sample count, visits, the version digest and two outline blob pins | none | ~150 | none; Michael judges the plateau shapes at P698 |
| P695 | gameplay-dev | P694 | **Generated skirmish wiring**: `MatchSetup.map_spec` and its dictionary (`MatchSetup.VERSION` 3: P708, #781, takes 2); the runner generates before `from_scenario` (the `DetRng` stream, the template scenarios); `Replay.FORMAT` 4; the resume; `MapCode`; the catalog's three ids as landscape types; `MapPreview` by map code | replay and resume of a generated match, code round-trip, catalog and trophy keys unchanged | none | ~350 | none |
| P696 | qa-engineer + release-engineer | P695, P686b, P689b, P694c, P656g | **Quality suite and CI**: the quality suite's second half (0 kit fallbacks: needs P686, P686b and P689b; the ground edges count by P694c's 37 patterns, so a nearest-piece substitute counts as well as a missing key), per-version digests; `run-sim-smoke.sh` keeps `--map kestrel/heron/curlew/all` as the landscape types, the map seed from the match seed; `balance.yml` seed sweep (types x sizes x seeds, both seats). 2026-12-10 (lead, flag stability): `--map` keeps its fixed maps; the landscape types are the new `--landscape kestrel/heron/curlew/all` with `--size N` (default 56, never with `--map`), map seed (match seed + 1) / 2 so `cross` plays each map from both seats; the sweep is balance.yml's `generated` suite (a set per type and size, 20 seeds = 10 maps x 2 seats, 180 matches, dispatch only); the 200-seed quality sweep is its own workflow (`mapgen-quality.yml`, report only, no 0-gate yet), the shard suite a 54-map sample with the fallback count pinned (P696a: smoke and balance; P696b: the suite and the sweep) | `test_smoke_map.gd`, `test_ci_balance_maps.gd`, the suite | none | ~150 (scripts) | none; then the **balance run in Actions** |
| P697 | ai-dev | P683, P695 | **AI on generated maps**: the 30-seed suites per type; fixes they find (no map-specific code). 2026-12-03 (lead): the bar was 6000 ticks (AI test plan above) and is now 7500, from the authored control (ai-maps run 47206361945: the authored maps met every rule at a median of 6180-6390 and at the latest 6375-6585); generated matches play 9000 ticks. 2026-12-09 (Michael, row 93 option 1): on generated maps the first wave is judged at the all-in, t8115 (Normal's `all_in_tick` 8100), the AI unchanged, and (lead) its first kill by the match end (9000), "never" still failing; the authored control and the refinery rule keep 7500 (evidence: `docs/proof/row93-first-wave-evidence.md` on branch `claude/row93-wave-evidence`: 32 of 47 late first waves were the all-in, 25 never had a 4000 army before it, 7 were held home by a threat) | AI generated-seed suites | none | ~200 | none |
| P698 | touch-ux-dev | P691 (Michael's yes), P695, P697, P688, P694c | **Players get it**: today's map select shows the three landscape types (new titles), a size choice, "New map" and the map code under the preview; the deploy card shows the type and the code; the catalog no longer lists the three fixed maps | menu suites at the six sizes | new `terrain-high-ground`, `terrain-ramps`, `terrain-woods`, `terrain-houses`, `terrain-bridges`, `buildings-ramp-clear`, `menus-new-map`, `menus-map-code`; `terrain-basics` and `terrain-blocked` updated | ~250 | **Michael** (phone: each type at two seeds, both orientations) |
| P699 | architect + lead | P698, the balance run | **Close-out**: GDD "Maps" rewritten; ROADMAP row ticked; ADR 0053 and ADR 0033 notes; which tests of the three fixed maps the generator suites now cover (retire those, keep the rest as fixtures); ADR 0055 status | docs | none | 0 | 1 docs lens |

HOW_TO_PLAY: every relief and generator row lands in P698, the PR in which players first see the
features. Rows under "Not yet in the game" take `later-` ids, and an id never changes, so drafting
them there early would only retire ids later.

### Order, lanes and the critical path
- **Before anything:** P680 accepted. The in-flight P656d rows finish first or beside it (see
  below); P685 needs P656d3 merged.
- **Lane S (sim, gameplay-dev):** P681 → P681b (now, beside P682) and P682 → P694 (after P693b).
- **Lane G (generator, gameplay-dev):** P693a (after P681) → P693b (after P681b) → (P694 in lane
  S or here) → P695. P694c (after the budget-out fix) runs beside P695 and merges before P696 and
  P698; P694d follows P694c.
- **Lane V (view, gameplay-dev):** P685 and P690 (after P681, in parallel) → P686 → P687 →
  P687b → P689b. Beside it: P685b (after P685 and P681b, beside P686) and P686b (after P686 and
  P685b, beside P687 and P687b, merged before P689b).
- **Lane P (art-director):** P688 → P688c → P689a, from acceptance on, beside every gameplay
  lane.
- **Lane A (ai-dev):** P684 (after P681, if transpose) and P683 (after P682 and P681b) → P697
  (after P695).
- **Then:** P691 (joins S, V, P and P684) → Michael's gate → P692 beside it; P696 after P695;
  P698 after P691's yes, P695 and P697; the balance run; P699.
- **Critical path:** P681 → P685 → P686 → P687 → P687b → P689b → P691 (gate) → P698. The
  generator lane (P693a → P695, five rows) runs beside it and should be ready by P691's gate.
  The amendment's rows stay off it: P681b and P685b are small and start now; P686b runs beside
  P687 and P687b and must merge before P689b (both edit `WallLayer.gd`); P688c runs beside the
  view lane, with fixture pieces in P686b until it lands. P681b gates P693b and P683, so it is the
  first of the four to start.
- **Shared files** (verify the combined tree before the second of a pair merges; one read-only
  interaction review when both touch the same system): `MapDef.gd` (P681, P693a), `MapRelief.gd`
  (P681b, P693b reads it), `Relief.gd` (P685, P685b), `WallLayer.gd` (P686, P686b, P689b),
  `UnitLayer.gd` (P687, P687b), `PlayerView.gd` (P683, P684), `AiEconomy.gd` (P683, P684),
  `MatchSetup.gd` (P695, P698), `scenes/main.tscn` (P691, P698), `IsoAtlas.gd` (P686, P687),
  `data/rules.tres` (P681, P681b), `test_map_fairness.gd` (P684, P691), `MapGen.VERSION` and the
  generator pins (P694c, P695: the second to merge re-pins), `data/maps/tutorial_*.tres` and
  `test_guide_view_only.gd` (P694d and any tutorial row in flight), `test_map_outlines.gd`
  (P694d, P691).

### Look gates
- **Michael:** P688 (relief kit sheet), P688c (corner and wide ramp sheet), P689a (props sheet),
  P691 (the showcase on the phone:
  plateaus, ramps, a cliff into water, bridges, woods, houses, silhouettes behind cliffs, fog on
  plateaus, both orientations, zoom 0.75-2.0), P692 (the phone perf card), P698 (generated maps of
  each type). No merge before his yes on P691 and P698.
- **Lead:** P686, P686b, P687, P689b in `walls_sandbox`.

### Owners of HOW_TO_PLAY rows
All in **P698** (touch-ux-dev writes them; gameplay-dev checks the rule text):
- `terrain-high-ground`: "Units on high ground see the ground below. Units below cannot see up
  until one of your units stands on a ramp or on top, or an aircraft flies over; then all your
  units can shoot up." Teach.
- `terrain-ramps`: "Ramps are the only ways up. Narrow ramps make chokes; wide ramps and ramps
  that wrap round a corner let a whole army climb at once. Cliffs block everyone except
  aircraft." Teach. (Amendment 2026-11-29.)
- `buildings-ramp-clear`: "You cannot build on a ramp or right next to one."
- `terrain-woods` (and `terrain-blocked` reworded from scrub to woods): "Soldiers walk through
  woods; vehicles drive round."
- `terrain-houses`, `terrain-bridges`.
- `terrain-basics`: cliffs and rock outcrops stand up and hide what is behind them; a hidden unit
  shows as a hatched shape (P656d3's line, reworded).
- `menus-new-map`, `menus-map-code`.
- The tutorial (ADR 0044) gets a high-ground drill in a later row, from the Teach marks; not in
  this plan.

## Amendment (2026-11-29): wider and corner ramps
Row P680b (branch `claude/p680b-ramp-shapes`, base `main` at bd0ebabd). Decisions: ADR 0055's
"Amendment (2026-11-29)" (R1-R8), from Michael's yes to wider ramps and to corner ramps, and his
yes to the ne/nw preference (all 2026-11-29, through the lead). The rows P681b, P685b, P686b and
P688c are in the table above; P683, P686, P687, P691, P693b and P696 were edited for them.
- **Data:** `data/rules.tres` `ramp_width_max` 4 -> 8 and the new `ramp_corner_depth_min` 2
  (P681b; `defs_hash` moves, no golden, no exception number). `MapGenPresetDef` gains R8's ten
  ramp fields, in the three preset files (P693b; with its `MapGen.VERSION`).
- **`MapRelief.RAMP_STRIDE`** 6 -> 7 (`shape` replaces `filled` with the same 1 for straight
  ramps, then `depth`), so P685's code reads straight ramps as before and shows corners flat
  until P685b. P681b may land before or after P685.
- **No Command, no kernel, no movement code, no new height level.**
- **Risks:** (1) the page: the corner band is an estimate (about 612 of 640 tallest-first, about
  700 in kit order); P688c pins it, and the levers are the dim by `self_modulate`, then corners n
  only. (2) Corner sites: organic plateau edges may rarely hold two straight runs of 3 or more
  cells at a corner, so the corner share may fall below the preset's; lever: P693b straightens
  the edge cells at a chosen corner before it cuts the ramp (deterministic, inside the visit
  budget). (3) Wheel tracks tiled across an 8-wide ramp (P688c re-bakes the plain pieces
  trackless). (4) `data/rules.tres` starts a `balance.yml` run on P681b's PR; the lead accepts or
  cancels it.
- **Michael's answers** (2026-11-29, ADR 0055 amendment): R1 A, the largest width 8 (Highlands up
  to 6, Open Plains up to 8); R2 B, all four corners now (16 corner pieces, `ramp_corner_climbs` 15,
  s as class 2). His look note on the first P688c sheet: ramps darker than both levels, and the
  edges at a ramp in the slope's earth colour (R5).

## Amendment (2026-11-29): natural outlines (P694c, P694d)
Row P694c (branch `claude/p694c-outlines-plan`, base `main` at 0754784f). Michael approved the
pre-rendered edge pieces of P656g (rock edges with rounded corners and uneven sides, shores
coloured by the neighbouring terrain, standard and heron kits) on one condition: "they must be
used properly in map layout". Today the generator and the hand maps still make straight,
rectangular rock and water, which look man-made even with soft pieces. Decisions: ADR 0055's
"Amendment (2026-11-29, P694c)". No Command, no sim state, no kernel, no World golden in P694c.

### What makes the straight and square shapes today
- **Opening and closing with a 3 x 3 square** (`MapNoise.open`, `close`): every result is a union
  of 3 x 3 squares, so each blob's extreme points become flat 3-cell sides with square corners.
- **Raised corners** are `corner_raise` squares (`MapLandforms.build`): straight sides of 10 on
  Highlands. **Ridges** walk straight for 4 steps and may keep the heading.
- **The river** is the band |x - y| <= half: a perfect grid diagonal, which is a straight screen
  vertical; the noise wobble only shifts it by whole steps. **The start zones** are Manhattan
  diamonds, so a plateau or lake cut by one gets a 45-degree staircase up to `start_clear` long.
- **Rock** in generated maps is only the pocket fill (`MapCheck._fill`): whatever shape the
  unreachable pocket had, about 8 blobs a map, many 1 cell wide.
- **Woods** are `_scatter` speckles: up to 28 random cells in a 7 x 7 square, ragged by design
  (P689b's tree spill). **Ore** fields are 3 x 3 blocks (balance and the blend kit, below).

Measured on 72 maps (3 types x sizes 48 and 64 x seeds 1-12, `main` 0754784f, a script outside the
repo; not a pinned test):

| Class | Type | Longest straight run, median / max | Longest staircase, median / max | Square convex corners | Rectangular blobs (4+ cells) | Cells outside the 37 patterns |
| --- | --- | --- | --- | --- | --- | --- |
| water | Open Plains | 9 / 14 | 2 / 7 | 42 % | 42 of 106 | 0 |
| water | River Valley | 4 / 4 | 12 / 24 (the river) | 7 % | 6 of 82 | 0 |
| water | Highlands | 6 / 15 | 2 / 5 | 45 % | 35 of 75 | 1 |
| rock (pockets) | all three | 5-9 / 15 | 2-5 / 11 | 7-13 % | 21 of 539 | 884 |
| raised | all three | 9-11 / 22 | 5-8 / 16 | 13-21 % | 33 of 447 | (relief kit is total) |

### The outline rules (measured on the cell grid)
Bits as `TerrainKit`: edges ne (0, -1), se (1, 0), sw (0, 1), nw (-1, 0); diagonals n (-1, -1),
e (1, -1), s (1, 1), w (-1, 1); off the map counts as the cell's own class. Outlined classes:
**water** (`~`, with bridge `=` read as water, as P689b's view reads it), **rock** (`#`) and
**raised** (`levels` not `LOW`). An outline edge is an in-map side between a cell of the class
and one outside it. Exempt: edges that touch a kept cell (`MapRamps`' ramp frames, exported as
`Result.kept`) or a 4-neighbour of one, and edges whose outer cell is a crossing (bridge or ford).
Every number below is a field of `MapOutlineDef` in `data/mapgen/outline.tres`; the presets
reference that file, and the tests read it.

| Rule | Definition | Value | Held by |
| --- | --- | --- | --- |
| O1 straight run | the longest run of collinear outline edges facing the same way | <= `run_max` 5 | the pass (a run it cannot break is a miss) |
| O2 staircase | the longest chain of cells along a diagonal with the same two adjacent open edges (a straight screen horizontal or vertical) | <= `stair_max` 6 | the pass |
| O3 square turns | a turn of the outline (convex or concave) is square when both legs are at least `square_leg` 2 edges; square turns per map and class | <= `square_permille_max` 100 per mille | the suite |
| O4 square per blob | square turns of a blob of at least `blob_cells` 12 cells (a rectangle has 4) | <= `square_per_blob_max` 1 | the suite |
| O5 notches | turns x 1000 / outline edges, per blob of at least `blob_cells` | >= `turn_permille_min` 300 | the suite |
| O6 edge class | every water and rock cell, and every raised cell outside the kept frames, is one of the 37 exact patterns (below) | 0 cells outside | the pass (repair; misses counted) |

Not used: an area/perimeter bound. The 4-connected perimeter of any orthogonally convex blob equals
its bounding box's, so a disc and a square of the same width score the same; the bounding-box fill
does not separate them either (Kestrel's rounded lakes fill 904 per mille). O3 and O4 do that job.
The rest of `outline.tres`: `passes` 2 (sweeps), `round` 2 (corner cut depth: 1 cuts the corner
cell, 2 a 3-cell staircase), `bump_permille` 400 (share of breaks that bump out rather than notch
in), `cells_max` 1,200 (the boundary list cap, the cost bound). Starting values; P694c tunes them
on the quality grid, data before code.

**The 37 exact patterns** (a cell of class K; "open" = a neighbour outside K): base (no edge, no
diagonal open: 1); inner `<d>` (no edge open, exactly diagonal d open: 4); side `<e>` (exactly edge
e open, the two diagonals away from e in K, the two beside it free: 16); outer `<d>` (the two
edges at diagonal d open, d open, the opposite diagonal in K, the other two free: 16). The other
219 of the 256 neighbourhoods have no exact piece: two opposite edges (a 1-wide line), three or
four (a tip, an island), an edge with a diagonal away from it, an outer corner whose own diagonal
is in K (a diagonal pinch) or whose opposite diagonal is open, and no edge with two or more
diagonals open. O6 for raised ground also means no 1-cell line, no tip and no diagonal pinch.

### The pass (`MapOutline`, pure, integer, no new draw)
- **Order:** landforms and ramps as today, then the water pass, then the raised pass, both with
  the ramp frames kept (so P693c's ramp shares do not move); then features; then `MapCheck`,
  whose pocket fill is followed by the rock repair.
- **Steps per class:** (1) the boundary list: cells of the canonical half (index not above its
  partner's) with a 4-neighbour of the other side, row-major; (2) `passes` sweeps: a square
  convex corner is cut `round` deep, a square concave corner filled the same way, a run longer
  than `run_max` gets a 2-cell notch or bump one cell deep, a staircase longer than `stair_max` a
  2 x 2 notch or bump at its middle; the position is the run cell of least noise (ties: the lower
  index), notch or bump by `field % 1000 < bump_permille`; (3) a repair sweep: a cell still
  outside the 37 patterns is cut if the guard allows, else it is a miss. Each change writes the
  cell and its partner (`MapSym.set_byte`) and adds its 3 x 3 window to the list.
- **A change is taken only when:** the cell is not kept (frames, their 4-neighbours, crossings);
  a fill obeys the class's ground rules (water only on dry `LOW`, raised only dry and outside the
  start zones); the connectivity guard holds (a fill never disconnects low ground: its walkable
  4-neighbours stay one arc in its 8-ring; a cut never splits a plateau top); and every cell of its
  3 x 3 window stays in the 37 patterns, for the class and, where the other side is outlined too
  (water against raised ground), for that side. So the pass can only join low ground, never cut it:
  P694's commonest failure (starts cut apart) cannot get more frequent through it.
- **Determinism and symmetry:** no `DetRandom` draw is added (the choices read the symmetric noise
  field the core already drew), the order is fixed, and only the canonical half is visited, so
  both halves stay exact images. `MapGen.VERSION` 5.
- **Raised corners** become the quarter disc x^2 + y^2 < r^2 (integers) round each axis corner, with
  r = `corner_raise` + field x `corner_wobble` / 1000 per cell (new preset field, Highlands 3).
- **Rock pockets:** after the fill, a rock cell outside the 37 patterns becomes water when a
  4-neighbour is water (two sweeps); one left is a miss. A pocket enclosed by cliffs alone stays
  rock. This changes P694's note "a pocket becomes rock" for those cells only.
- **Outline rules never refuse a map:** O1-O6 are held by construction and O3-O5 by the preset
  numbers, proven by the quality suite; `Result.outline_misses` counts what the pass could not
  fix. A miss is a look defect, not a reason to re-roll, so the re-roll rate and its cost do not
  rise.

### Cost
- **Bound:** per attempt at most 2 x (size^2 + (`passes` + 1) x `cells_max`) visits (one visit per
  cell and window, `MapNoise`'s convention), plus 2 per filled pocket cell. At 64 x 64: 2 x (4,096 +
  3 x 1,200) = **15,392 per attempt**, 153,920 over 10 attempts. The canonical boundary lists
  measured today are at most 552 cells (raised, River Valley, 64), so `cells_max` has 2x margin;
  past it the pass stops and counts the rest as misses, so the bound is hard.
- **Fit:** P694 measured a worst of 2.68 M on 120 maps. Measured again on 40 seeds per type at 64
  (`main` 0754784f): worst 1.62 M / 2.04 M / 3.00 M; the worst attempt costs 335k / 253k / 390k
  (Open Plains / River Valley / Highlands). So 3 M already holds only 7 worst-case Highlands
  attempts, and **Highlands 64, seed 6 runs out today**: 9 attempts, 2,999,032 visits, `ok` false,
  `fallback` false, an empty ground grid. P694c adds at most 3.9 % per attempt; 7 attempts still fit
  (3 M / 405.5k = 7.4).
- **Trade:** P694c spends up to 3.9 % of an attempt and keeps `visit_budget` at 3 M. It needs the
  **budget-out fix** first, a separate small PR (a B row; the lead numbers it): `MapGen.generate`
  returns `if result.ok or budget.exceeded: return result`, so a budget-out gives no map, while
  ADR 0055's P694 note says the fallback recipe is built; the fix breaks the loop on `exceeded` and
  builds the fallback (its own budget), with a test on Highlands 64 seed 6. If the suite then shows
  budget-outs above P694's pinned bound, the lever is the ramp scan's charge estimate
  (`MapRamps.SCAN_COST` 40), not this pass; raising the 3 M is question O-Q2.

### How the edge pieces cover every generated outline
- **Ground edges (`TerrainKit.edge_key`, P656g):** shores and rock edges have side, outer and
  inner pieces in four directions: exactly the 37 patterns' 13 keys (base, 4 sides, 4 outer, 4
  inner). O6 keeps every water and rock cell in the 37, so a generated map asks only for keys that
  exist. `tests/view/test_edge_classes.gd` pins the bridge: for each of the 37 patterns
  `TerrainKit.edge_key` returns that pattern's key, for the other 219 it substitutes, and
  `MapOutline.edge_class` agrees cell by cell on 20 generated maps. P696 counts a cell outside the
  37 as a fallback even where a substitute key exists, as well as a missing key.
- **P656g's colours by neighbour** need, in the standard and heron kits, each of the 12 masks for
  every land terrain a generated shore or rock edge can meet: grass, sand (fords), woods (scrub),
  rock and water; a house reads as grass and a bridge as water (P689b). Generated maps use only
  kits with that set (P695's look choice), never `crags` until it has them.
- **Relief pieces** (`WallKit`) are total over their masks: the face reads 3 front bits, the rim 3
  back bits (`RIM_OF`, all 8 entries), the foam 3 bits, so no raised outline can miss a piece;
  O1-O5 on raised ground are for the look. Ramps keep their counted fallback (P686b).
- **Not covered by this row (lead):** the blend kinds (ore, woods, sand) have side and corner
  pieces only, so only rectangles more than one cell apart are exact for them; woods speckles and
  ore fields one cell apart will show in P696's count (O-Q3).

### Hand maps
Rectangular blobs found (component equal to its bounding box, at least 4 cells; same script):
- **Kestrel Flats:** rock 7 of 13 blobs, and two U-shaped wall rings with straight runs of 12;
  woods 8 of 8 (3 x 2); sand 8 of 10; ore 6 of 6 blocks. Its two lakes are rounded (fine).
- **Heron Fords:** rock 8 of 12 (3 x 2); water: two 14 x 4 river arms (runs of 14) and the 22 x 6
  river with runs of 12; a 60 x 10 sand belt (a straight run of 60); woods 8 of 8; ore 6 of 6.
- **Curlew Crags:** rock 18 of 26 (12 x 4 and 8 x 4 bars, runs of 12) and 92 rock cells outside the
  37 patterns (the 1-wide crag rings); woods 8 of 10; sand 2 of 5; ore 8 of 8.
- **tutorial_basics:** a 2 x 10 rock bar (run of 10), a 3 x 2 pond in a sand ring, 2 ore blocks.
  **tutorial_drills:** a 2-wide rock bar, 2 ore blocks.
- **Fixtures:** `walls_sandbox` (4 rectangular plateaus, a 12-cell water edge: the relief piece
  tables need straight runs), `perf_arena` (4 rock bars, a run of 26; 4 woods blocks),
  `perf_bases` (4 rock blocks), `controls_test` (a rock run of 16).

Decision (O-Q1 A recommended): **the tutorials are reshaped in sibling row P694d**, because players
keep seeing them; **Kestrel, Heron and Curlew are not reshaped**: they leave the catalog in P698
(question 8) and stay frozen fixtures for about 30 test paths (the `REST` digests of three
scenarios in `test_relief_flat_maps.gd`, the wall-touch counts, Kestrel's field pins, the AI and
smoke suites), and players keep seeing them only until P698. The perf maps, `walls_sandbox` and
`controls_test` stay as they are (goldens and piece tables); P692 and P691 author their new
landforms to the rules.

### Goldens and fixtures
- **P694c:** no World golden and no replay fixture moves (no generated map is in a match before
  P695). Re-pinned with `MapGen.VERSION` 5: `PINNED_VERSION` and the code and data digest
  (`test_mapgen_version.gd`), the per-version map and landform digests, `PINNED_VISITS`
  (`test_mapgen_features.gd`). If P695 merges first with a pinned map code or a generated-map digest,
  P694c re-pins it in the same PR (and the other way round). `data/mapgen/**` starts a
  `balance.yml` run; the lead cancels it (no match uses the generator yet).
- **P694d: exception 30** (the next free one after ADR 0056's 29; take the next free one if
  another row takes 30 first): `GOLDEN_HASH` / `GOLDEN_TICKS` (landscape and portrait) of
  `test_guide_view_only.gd` and, if it moves, `GOLDEN_COMMAND_WORDS`; the `tutorial_basics` entry of
  `REST` in `test_relief_flat_maps.gd` (its units' paths change). `test_wall_maps.gd`'s counts
  (13, 6) are not hashes and move with the maps. Every other golden (`golden_hex`,
  `bases_golden_hex`, the skirmish `REST` entries) stays.

### Order
- The budget-out fix → **P694c** (beside P695; they share only the generator pins) → **P694d**.
  P694c and P694d do not touch `MatchSetup` (P695 takes `MatchSetup.VERSION` 3 after P708's 2,
  #781). P694c merges before P696 (its count) and P698 (Michael's gate on generated maps). P694c
  needs neither P656g nor P695; the coloured-key half of the coverage test lands with whichever
  of P656g and P696 is later.

### Tests (P694c, headless)
- `tests/sim/mapgen/test_mapgen_outline.gd`: the 256-pattern table (37 exact, by name); crafted
  grids: a 10 x 6 rectangle (no square turn left, runs at most 5, area within 15 %), runs of exactly
  5 (untouched) and 6 (broken), a staircase of 7, a 1-wide water gap between a lake and a plateau
  (no fill closes it), a tip, a pinch, a kept ramp frame (byte-equal), a pocket by water (water) and
  by cliffs alone (rock); a corner disc's cell count; on P694's 54-map quality grid plus 20 seeds
  per type at 64: O1, O2 and O6 on every map, O3-O5 within `outline.tres`, 0 misses, exact symmetry,
  `MapCheck` valid, low ground never split and plateau tops never split (labels before and after),
  ramp frames byte-equal, ramp shares as P693c's asserts, re-rolls within P694's pinned bound, the
  pass's charge per call within its bound; `MapOutlineDef.problems()` on every field.
- `tests/view/test_edge_classes.gd` (above).
- The purity scan of `game/sim/mapgen` covers `MapOutline.gd` (no float, no Node, no `randi`).

### Mutants (P694c, about 10)
1. `edge_class`: an outer corner with its own diagonal in K accepted (pinch). 2. A side with a
diagonal away from its edge accepted. 3. The run break at `>= run_max` instead of `>`. 4. A 1-cell
notch instead of 2. 5. The connectivity guard always true. 6. The kept mask ignored. 7. The partner
write skipped. 8. The repair sweep not charged. 9. `cells_max` ignored. 10. The pocket repair
choosing water without a water neighbour. 11. The corner disc `<=` for `<`. Each has a test above
that fails.

### Risks
1. **Shrinking blobs:** cuts are taken more often than fills (the guard refuses some fills), so
   plateaus and lakes lose a few cells; lever: the preset thresholds. Ramp shares cannot move (the
   pass runs after the ramps).
2. **Misses:** a run between a lake and a cliff may have no legal notch; the suite needs 0 on its
   grid, production tolerates them (a look defect). Lever: `outline.tres`, then the landform
   numbers.
3. **The budget** is already exceeded by one Highlands 64 seed in 40; the fix is a prerequisite and
   the lever is outside this pass (Cost).
4. **P696's 0** also depends on the blend kinds and on P656g's rule for a shore cell with two land
   neighbours (O-Q3, O-Q4); this row does not decide them.
5. Kestrel, Heron and Curlew show rectangular rock with the new pieces until P698 (O-Q1).

### Questions
- **O-Q1 (Michael): answered A, 2026-11-29 ("Nej, lad dem være").** Kestrel, Heron and Curlew until P698. **A (recommended):** left as they are;
  they leave the catalog in P698 and stay test fixtures. B: reshaped now in a further sibling row
  (map data only, but it re-pins three `REST` digests, the wall-touch counts, Kestrel's field pins
  and every AI and smoke suite on them, for maps that leave the game in P698).
- **O-Q2 (Michael, only if the suite shows budget-outs after the fix):** raise `visit_budget` from
  3 M to 3.6 M (the phone target of 150 ms typical and 400 ms worst still read from CI's
  `mapgen_ms`). Recommended: no for now; first the ramp scan's charge estimate.
- **O-Q3 (lead):** blends for woods and ore in P696's count: woods' ground without blends under
  trees, outer and inner blend pieces (art), or the blend kinds left out of the count.
- **O-Q4 (lead, P656g):** which colour a shore or rock edge takes where two land terrains meet it
  (a ford's bank, woods beside a lake), and whether P656g counts that as a fallback.

## The in-flight P656d work (question 15)
- **#733 (P656d1, ground wiring and the stone rule): merges as planned.** Nothing in it conflicts.
- **d4b (`claude/p656d4b-boulder`, the stone set): merges as planned.** The boulders are ground
  decoration and suit the natural look.
- **d3 (`claude/p656d3-silhouettes`, 744d5d70): merges its code, with the walls off in the main
  scene.** Its commit 4f9c3189 ("walls_enabled on in the main scene") must be reverted on the
  branch before merge: otherwise `main` shows today's man-made rock rings raised on all three
  maps. Its commit 0bf9eb72 (walls on in the perf arena) stays, so the perf card keeps counting
  the silhouette call. Its look gate is judged in `walls_sandbox` and the silhouette capture,
  not on Kestrel, Heron or Curlew, which will not ship as they are. Its HOW_TO_PLAY line about
  walls describes nothing players see while the flag is off; the lead either holds it for P698 or
  merges it as is, and P698 rewords it.
- **The flag goes on in P691** (the showcase map), with `MapDef.relief` as a per-map opt-in, so
  the tutorials and the old maps stay flat. Players see relief when P698 ships the generator.
- **ADR 0053's amendments:** A5's 224-row budget and A8's "placement keeps the flat inverse"
  are superseded; A1, A4, A7, A9 and A10 are extended; A2, A3, A6, A11 hold (ADR 0055 §9).

## Balance runs (GitHub Actions only, never in a session)
- **After P691** (optional, the lead's call): one run on the showcase map, both seats, to see
  that the sight rule does not decide matches by seat.
- **After P696 (required):** the seed sweep: three types x three sizes x 20 seeds x both seats,
  Normal and Hard. Read: the seat split (the balance gate's seat check, ADR 0031; the harness's `seat` labels become left and right on transpose maps), the median length against
  the Phase 5 target, stalls 0, re-rolls per seed.
- **After P698 (required before ROADMAP is ticked):** the same sweep on the shipped `main`.

## Risks
1. **The sorted page.** The relief band (lit and dim) may not fit in 640 rows across three looks
   and four ramp directions. Levers: dim by `self_modulate` (halves the band) after the lead
   checks on the web preview that it keeps one batch; trim and pack tighter; relief pieces for
   the standard look only, as every look's fallback.
2. **Sprite count on large relief maps.** Thousands of static sprites cost CPU in the renderer
   on the phone. Pinned at 2,400 per 64 x 64 map; lever: per-row `_draw()` for the tops (one
   canvas item per row).
3. **Sorting on ramps and lifted props** is approximate between ramp cells and their side cliffs.
   The brute-force test bounds it; the look gate judges it. Back-facing ramps may hide their
   units partly with no silhouette.
4. **Generator quality.** "No ugly artefacts" is partly taste. The shape rules and the 0-fallback
   test catch the mechanical ones; Michael's P698 gate catches the rest. Lever: tune the preset
   data before the code. A preset change also changes the output, so `VERSION` covers the
   generator code and the preset data together, and the digest test forces the bump.
5. **Re-rolls and time on the phone.** Bounded by `attempts_max` and the cell-visit budget; CI
   reports `mapgen_ms`. If a type fails often, its preset is too tight.
6. **AI on unknown layouts** may stall at chokes or ignore plateaus. P683 and P697 test 30 seeds
   per type; `AiStall` stays the safety net. The balance sweep is the real check.
7. **Seat fairness under the transpose.** Tie-breaks by lower id, ADR 0033's diagonal ties and
   the AI's frames may favour a seat. P684 tests exact mirrored AI bases; the sweep reads the
   split.
8. **Old replays, resumes and codes** break at P681 (`STATE_FORMAT` 8) and at every generator
   version. Accepted (question 11); the refusal note says why.
9. **Scope.** About 25 PRs before launch; ROADMAP Phase 6 and 7 move back. Michael decides the
   phase (question 16).
10. **In-flight d3** turns the walls on in the main scene today (4f9c3189). If it merges
    unchanged, players see raised rock rings. Revert that commit on the branch first.
11. **Exception numbers.** 27 and 28 are taken here; another plan that re-pins before P681 must
    take 29 and up, or the two collide.

## Decisions for Michael
**Answered 2026-11-28: "Ja til alle", every question A (the recommended answer).**

The same 16 questions as ADR 0055's end, each with the recommended answer first.

| # | Question | Options | Recommended |
| --- | --- | --- | --- |
| 1 | High-ground advantage | A: sight only (low ground needs a spotter on the ramp, on top or in the air). B: A + 1 tile range shooting down. C: A + less damage from below | **A**: readable, no new number, the sight is a strong edge |
| 2 | Ramps | A: 3 wide (2-4), 2 long; 2 ramps on a plateau next to a start, 1-2 elsewhere. B: 2 wide, one each | **A**: chokes without stalls |
| 3 | Plateau tops | A: grass, sand, woods, houses; buildable; no ore and no starts on high ground yet. B: ore and starts up there now (one more view row) | **A**: smallest version; B later after the look gate |
| 4 | Houses | A: block the way, indestructible, hamlets of 2-5. B: destructible. C: garrison (later) | **A** |
| 5 | Bridges | A: over water only, 3 wide, indestructible, with fords. B: destructible (later) | **A** |
| 6 | Trees | A: scrub becomes woods with trees; soldiers through, vehicles round; no sight effect. B: A + hidden inside woods. C: a second dense forest | **A**: one rule players already know |
| 7 | Symmetry | A: transpose, left and right corners, a mirror image on the screen. B: half turn (top and bottom) | **A**: with cliffs, the half turn shows one seat the back of everything |
| 8 | Kestrel, Heron, Curlew | A: out of the menu with the generator, kept as test files, ids become types. B: keep as "classic maps" (+3 redesign rows). C: delete | **A** |
| 9 | Landscape types | A: three types with the old ids, titled "Open Plains", "River Valley", "Highlands". B: keep the old titles | **A**: trophies, wins and unlocks carry over either way |
| 10 | Sizes | A: 48, 56, 64. B: 56 only at first | **A** |
| 11 | Old replays and codes after a generator change | A: refused with a note. B: keep every old generator | **A** |
| 12 | Map seed and match seed | A: separate. B: one seed | **A**: replay a map with fresh randomness |
| 13 | Skirmish options now | A: type, size, "New map", preview, code shown; entering a code later. B: also enter a code now | **A**: the screen redo is parked |
| 14 | When relief turns on | A: the flag on with the showcase (P691), per-map opt-in; players get it with the generator (P698). B: only with the generator | **A**: Michael judges it in the real main scene earlier |
| 15 | In-flight P656d | A: #733 and d4b merge; d3 merges with 4f9c3189 reverted (walls off in main), perf arena walls on. B: hold d3 until P691 | **A** |
| 16 | Roadmap | A: a Phase 5 row before launch. B: after launch as an update | **A** (Michael's "best game"), with the scope risk stated |

Proposed ROADMAP row for answer 16 A (added at acceptance): "Natural landscape with playable
high ground and a skirmish map generator (ADR 0055, rows P680-P699): two heights with cliffs and
ramps, woods, abandoned houses, bridges and fords; every skirmish map generated from a map seed
in three landscape types and three sizes, transpose-symmetric, validated before use; replays,
resumes and map codes store only the spec. Numbers: 200 seeds per type and size validate with 0
kit fallbacks; generation at most 150 ms typical and 400 ms worst on the reference phone (CI's
report); draw calls 18 / 19 / 25; relief at most 2,400 sprites and 640 page rows; the balance
sweep's seat split within the balance gate's seat check (ADR 0031). Michael's look checks in P691 and P698."

Note (2026-12-15, Michael): the ROADMAP row's "validate with 0 kit fallbacks" now reads "validate
with 0 problems, and the kit fallbacks are counted and reported"; the row above stays as accepted.

## P699 close-out (2026-12-15)
Docs only: the GDD's "Maps (MVP)" is rewritten for generated maps; ADR 0055, ADR 0053 §7 and
ADR 0033 carry dated notes; the ROADMAP box stays open with a status line. Retiring the fixed maps
is a later row (policy, the lead, 2026-12-15), not part of P699.

### The three fixed skirmish maps: nothing is retired
The catalog (`data/maps/catalog.tres`) still lists the twelve `skirmish_kestrel_flats*`,
`skirmish_heron_fords*` and `skirmish_curlew_crags*` scenarios as the **templates** of the three
landscape types (factions, rules, spawns; the generator supplies the map). Their own fixed maps are
still played, so every test that loads them stays:
- **The menu fallback:** with generation off, or when no seed in `SEED_TRIES` gives a usable map,
  the template's own map is played (`MapSelect`, `GeneratedMatch.skirmish_enabled`).
- **CI controls:** the balance and gate sets play Kestrel Flats by default
  (`scripts/ci/balance-plan.sh`, `map kestrel`), the `maps` suite plays Heron Fords and Curlew
  Crags, the ai-maps run keeps an `authored` control on all three (`ai-maps.yml`,
  `run_generated_ai.gd`), and `verify.sh`'s smoke plays Kestrel Flats. `run-sim-smoke.sh --map` is
  a stable flag (CLAUDE.md).
- **Looks, demos and tools:** Heron Fords and Curlew Crags are the only maps with the `heron` and
  `crags` ground looks (generated maps use the default look); the Curlew Crags demos, the capture
  tools, the dev menu and `tools/artgen/same_scene_ground.tres` load them. The showcase serves the
  dev scene and the perf arena's showcase kind.
- No mission, trophy or the main scene loads them (`main.tscn` starts `controls_test`).

The tests that load the fixed maps fall in two groups, both kept:
- **Properties of maps CI still plays:** `test_map_fairness.gd` (each map its own half turn),
  `test_ai_map_fords.gd`, `test_ai_map_crags.gd`, `test_ai_map_stall.gd`,
  `test_ai_map_placement.gd`, `test_kestrel_flats_scenarios.gd` (the twelve templates), the heron
  and crags ground-look and kit suites, `test_ridge_band.gd`, `test_ridge_shadow.gd`,
  `test_ci_balance_maps.gd` and the smoke `--map` suites. The generator suites
  (`tests/sim/mapgen/test_mapgen_fairness.gd`, `test_mapgen_symmetry.gd`,
  `tests/core/test_generated_match.gd`, the ai-maps rules) check the same kinds of property on
  generated maps only, so none of these is covered twice.
- **Fixtures and goldens** that need a real map: `kestrel_rig.gd` and its suites, the determinism
  goldens (`test_relief_flat_maps.gd`, `test_mission_no_drift.gd`, `test_mirror_unmoved.gd`,
  `test_ground_look_hash.gd`, `test_seat_symmetry.gd`, `test_ore_kinds.gd`), the menu-flow, HUD,
  e2e, view and tool suites, and the generated-path suites that use Kestrel Flats as their template.

The closest to dead is `test_map_select.gd`'s catalog case, which also loads the three fixed maps:
it now checks the fallback path only, and stays while the fallback does.

**Gates to retirement (a later row, if Michael asks):** `run-sim-smoke.sh --map`, the balance
default and `maps` sets, the ai-maps `authored` control and the menu fallback all move to
generated maps or are dropped; the `heron` and `crags` looks move onto generated types or retire;
the demos and capture tools move to generated or fixture maps. Only then do the fixed-map tests
above lose their subject.

### The ROADMAP box: what is met and what is open
- **Met:** every skirmish map generated from a map seed in three types and three sizes (SMALL
  back since #1185), transpose-symmetric, validated before use; replays, resumes and map codes
  store only the spec (P695); the draw calls 18 / 19 / 25 (`PerfBases`, pinned by
  `test_perf_bases.gd`); ai-maps on generated maps 48 / 56 / 64 = 82 / 86 / 88 of 90 (#1179).
- **Open:** "200 seeds per type and size validate with 0 kit fallbacks". The latest quality sweep
  (`mapgen-quality.yml` run 49404085895, `MapGen.VERSION` 13) has 0 problems and 0 asymmetric maps
  in every type and size, but ground-edge kit fallbacks of 243 / 188 / 155 (kestrel_flats 48 / 56
  / 64), 576 / 673 / 831 (map_2) and 403 / 492 / 598 (map_3), 3,759 in all; the fallback recipe
  ran on 1 map of map_3 56 and 5 of map_3 64. Row 155 left a residue on purpose (a1), and P696
  made the sweep report-only. The number needs Michael's amendment before the box can be ticked.
  - Decided (Michael, 2026-12-15): the fallbacks are counted and reported, not a gate; the box
    reads "200 seeds per type and size validate with 0 problems, and the kit fallbacks are
    counted and reported". This point is met.
- **Open:** the balance sweep's seat split. The `generated` suite last ran on branches on
  2026-12-10 (runs 48464946554 and 48526870089), before #1179; a fresh run on `main` is
  dispatched (49496470292).
  - 2026-12-15: run 49496470292 had 63 of 180 matches time out (35 %); the box stays open. Fixes
    are in progress in the rows Flow-cache (s10, `flow_cache_size`) and AI close-out (s7, the
    search fix).
- **Open:** generation time (150 ms typical, 400 ms worst) and the relief budgets (2,400 sprites,
  640 page rows) on the reference phone: PerfRelief's card lines, read from Michael's phone card on
  the showcase and perf scene.
