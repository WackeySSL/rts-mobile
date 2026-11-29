# Plan: the factory gate and drive-out, the tanker's unload, and lithium for Facet

Date: 2026-11-29. Author: architect, on branch `claude/exit-unload-plan` (base `main` at 23ad621b).
Rows P790-P822 (P790-P899 were unused on `main` and on every remote branch; checked with
`git grep` over `docs/`).

Decisions:
- `docs/adr/0060-production-exit-and-dock-unload.md`, **proposed** (parts 1 and 2);
- `docs/adr/0061-oil-and-lithium-fields.md`, **proposed** (part 3).

Both fit ADR 0059 (realistic FX, accepted, on `claude/fx-plan`, rows P750-P781): they use its
match clock, add no draw call, and reuse its flame and steam hosts for the pumping effects
(ADR 0060 §8).

Michael's requests (2026-11-29, translated; relayed by the lead):
- "Add an animation for when you've bought a tank: the gate in the building opens and the tank
  drives out of the building. And when the harvester delivers oil there should also be an
  animation that makes it more realistic."
- Part 3, "Same fields, lithium", refined the same day: "each resource area mixes oil cells and
  lithium-brine cells, so both factions still fight over the same areas"; Facet's refinery becomes
  a lithium plant and its tanker a brine collector.

## Goal
1. **Drive-out.** A bought vehicle comes out of its factory: the gate opens, the tank rolls from
   the doorway onto the apron, and the gate closes. Both factions, the walls the camera sees.
2. **Unload.** A tanker at its refinery parks in the bay, an arm swings over and connects, the load
   is pumped (a working light, a pulse in the hose, the refinery's flare or vapour), and the arm
   lets go as the tanker drives off. Ironward pumps oil; Facet pumps brine into salt pans.
3. **Lithium.** Every field mixes oil cells and lithium-brine cells in a fair chequer. Each side's
   tankers take only their kind, and each side's income per field equals today's. Facet's
   refinery and tanker get new names and a lithium look.

Hard rules kept:
- the sim stays integer and deterministic (parts 1-2 add one event int; part 3 adds a derived
  array and two rule ints);
- Commands stay the only input;
- every timing and balance number is in `data/*.tres`;
- 150 units at 60 fps: no new draw call, no per-frame allocation, bounded per-tick work.

**ROADMAP:** Phase 5 polish. The lead adds one row in the P810 PR: "Factory gate, drive-out, dock
unload (ADR 0060) and oil/lithium fields (ADR 0061), Michael's look check per row".

**Scope guard** (to the lead's follow-up list, not these rows):
- squads leaving barracks;
- aircraft lifting off pads;
- a tank silhouette inside the door before it spawns;
- doors on the hidden north and west walls (a view per facing);
- a terrain-bake version of the brine stages;
- sound for gates and pumps;
- Facet buildings in 3D (P659's decision).

## Today, in one table (citations in the ADRs' Context)
| Topic | Today on `main` |
| --- | --- |
| Spawn tick | PRODUCTION of step T (`game/sim/Sim.gd:104`); the first Command that can name the unit is applied in step T+1's COMMANDS (`Sim.gd:48-54`) |
| Spawn tile | the exit `(1, 3)` turned to the facing (`ProductionSpawn.gd:16-21`, `Buildings.gd:28-62`), else the next open ring tile (`ProductionSpawn.gd:111-134`); a closed ring or the caps hold the item at 100 % (`Production.gd:98-104`) |
| Rally | MOVE to the tab's rally point; harvesters SEEK (`ProductionSpawn.gd:171-183`) |
| Event | `[SPAWNED, id, x, y, type, owner, 0, 0]`, no producer (`WorldRows.gd:111-124`) |
| Heavy Yard (Ironward) | artgen SVG in game; bake tool and approved look on `main` (P644b/P644c), PNG path P644a2 not merged; one dark door box on +y (`vehicle_factory.tres:24`), no `anim` |
| Motor Hall (Facet) | artgen SVG; graphite and titanium slat door on +y (`renew_factory.tres:40-44`), no `anim` |
| Building animation | one `anim` loop per building (`BuildingLayer.gd:29-34`, `:758-790`); bake writes `<id>_anim_f<N>.png` (`bake_model.gd:175-192`); no one-shot element |
| Second door | ADR 0033 A4 answered yes, P195c-2 never merged: one door per model |
| Unload | RETURN → UNLOAD within 1500 milli of the dock; 25 credits a tick: 20 ticks (1.33 s) Ironward, 18 (1.2 s) Facet (`Harvest.gd:115-146`) |
| Cargo bar (UF1) | own tanker, only while selected (`TankerCargo.gd:13`) |
| Fields | terrain `ore`; `ore_cell`/`ore_amount`; 20 units a cell, +1 per 150 ticks to 20 (`rules.tres:23-25`, `Harvest.gd:187-195`); any harvester takes any cell (`Harvest.gd:244-275`) |
| Kernels | FLOW, TARGETING, SEPARATION, INTEGRATE, FOG only; none touches production, harvest or ore |

## Affected modules
| Area | Files | Rows |
| --- | --- | --- |
| Sim event | `game/sim/ProductionSpawn.gd` (`_spawn_from`, `_spawn_over_pad`), ADR 0007 §10 note | P790 |
| Drive-out (view) | new `game/view/ExitSlide.gd`; `UnitLayer.gd` (one call and the rig offset; it is 1000 lines, so the logic lives in the helper); `GroundFx.gd` unchanged | P791 |
| Doors (view) | new `game/view/BuildingDoors.gd`; `BuildingLayer.gd` (dress and play the `Door` child); `IsoSheetDef`/`IsoAtlas` (parts `door`, `door_e`) | P792, P796, P801 |
| Dock (view) | new `game/view/DockView.gd`; `UnitLayer.gd` (offset, heading); `TankerCargo.gd` (question 6) | P800 |
| Pumping FX | `AirFx.gd` (a per-building rate), after ADR 0059's P764/P771 | P804 |
| Art models | `assets/art/models/fossil/{vehicle_factory,refinery}.tres`, `assets/art/models/renew/{renew_factory,renew_refinery,renew_tanker}.tres`, STYLE.md | P793, P794, P796, P802, P803, P807, P818, P819 |
| Bake | `tools/prerender/bake_model.gd`, `BakeBuilding.gd` (door parts; detail parts follow a door `group`) | P795, P805 |
| Kinds (sim) | `UnitDef.gd`, `World.gd`, `WorldLoad.gd`, `WorldShape.gd`, `Harvest.gd`, `PlayerView.gd`, `game/core/MatchSnapshot.gd`, `data/rules.tres`, `data/units/{harvester,renew_tanker}.tres` | P811, P812 |
| Input | `game/input/OrderRules.gd`, `PlayerController.gd` | P813 |
| AI | `game/ai/AiEconomy.gd` (`_orient`) | P814 |
| Generator | `data/mapgen/*.tres`, `game/sim/mapgen/MapCheck.gd`, `MapGen.gd` (VERSION) | P815 |
| Fields (view and art) | `game/view/FieldLayer.gd`, `GroundLayer.gd:266`, `GroundAtlas.gd`, `assets/art/svg/fields/brine_*.svg` | P816, P817 |
| Texts | `docs/GDD.md`, `docs/HOW_TO_PLAY.md`, `data/help/how_to_play.tres`, display names, test pins | P820 |

## Command and data changes
- **No new Command, no `STATE_FORMAT` change.** Nothing in `native/`.
- **P790: the event.** `SPAWNED` slot 6 = producer id. Events are not hashed, so no golden moves.
- **View data** (`data/life_settings.tres`; not in `defs_hash`, but any `data/**` merge starts
  `balance.yml`):
  - P791: `exit_slots` 8 and `exit_slide_max_ms` 1400.
  - P792: `door_open_ms` 240, `door_close_ms` 300, `door_hold_max_ms` 2000.
  - P800: `dock_view_milli` 600, `dock_settle_ms` 200, `dock_back_milli` 1500 (question 4 B only).
  - P801: `pump_frame_ms` 180.
  - The values are starting points for Michael's gates. They are view numbers, not balance.
- **Art data:** the `door` and `dock` emitters (ground points) in the ArtModels, carried into each
  sheet's `emitter_points` by artgen (no tool change), and the `door`/`door_e` frame parts.
- **P811/P812: sim data.**
  - `UnitDef.harvest_kind` (0 FOSSIL, 1 LITHIUM; `defs_hash`).
  - `rules.tres`: `ore_mixed_percent = 200` and `ore_regrow_units = 1` (`RULE_SCALARS`).
  - `ore_kind` and `ore_mixed` derived at load and not hashed (ADR 0061 §2).
  - The snapshot carries `ore_kind`, `ore_mixed` and the effective `ore_cell_max`.
- **P815:** `data/mapgen/*.tres` `ore_w = 4`, `ore_h = 3`; `MapGen.VERSION` 6.
- **P820:** two `display_name`s, chosen by Michael.
- **Conditional P806** (question 2 = longer unload): `dock_ticks` in `rules.tres` (a balance
  number).

## Test plan (what is proven headless)
- **Event (P790):**
  - the producer id from a factory, a refinery's free tanker and an airfield;
  - 0 from scenario spawns, placed buildings and Carry inserts;
  - every existing golden is unchanged (no re-pin in the PR);
  - mutation: about 5 mutants (`game/sim`).
- **Drive-out (P791):**
  - the offset at birth is within 1 px of the `door` emitter, 0 at the end, monotone;
  - the duration is the distance over `type_speed`, capped;
  - a pause freezes it (`LifeClock`);
  - an order at once gives continuity (no jump beyond one frame's step);
  - no slide for a ring-walked unit, a NORTH or WEST producer, an unseen enemy tile, or `reduced`;
  - `UnitPick.row_position` follows the drawn rig;
  - at most `exit_slots` live;
  - no allocation per frame (the `test_effects_layer_frames.gd` scan pattern over the new files).
- **Doors (P792, P801):**
  - frames by age; open, hold, close;
  - the own pre-open from queue progress, and its `door_hold_max_ms` close when the spawn is held;
  - the enemy rig hidden for `door_open_ms`;
  - a site, `offline_until` and damage stage 2 hide the door; ghosts show none;
  - the arm sequence against scripted UNLOADs of 20 and 18 ticks; the release on leaving;
  - a pause freezes it; no allocation per frame.
- **Dock (P800):**
  - the docked rule (own: UNLOAD and `home`; others: still, within `dock_view_milli` of their own
    owner's bay);
  - the snap is bounded; the blend-out on leaving;
  - the heading;
  - the cargo-bar rule of question 6 (never an enemy's);
  - `reduced`.
- **Art rows:**
  - the door or arm element lies in the exit or dock cell's column on its wall (the pins of
    `tests/art/test_fossil_buildings.gd:316` and `tests/art/test_renew_buildings.gd:312-335`,
    extended to `door_e`);
  - frame count and crop; team share (ADR 0053's P644b gate for baked Ironward, ADR 0050 A3 for
    SVG) and KRITISK;
  - the same-scene audit; the atlas pins `TODAY_*` in `tests/view/test_iso_atlas_budget.gd`, under
    3584;
  - bake rows: the manifest and the recolour crops (`tests/art/test_recolour_real_bakes.gd`).
- **Kinds (P811, P812):** ADR 0061 §10, with determinism (two runs, the same hash), seat-swap
  symmetry and the mirror trajectory unchanged. About 5 and 10 mutants.
- **Input, AI, generator (P813-P815):**
  - the tap rule against the sim's scan, for every kind mix;
  - the AI's aim is an own-kind cell, mirrored for mirrored seats;
  - the generator's fairness on the digest seeds, VERSION 6 re-pinned.
- **Fields view (P817):**
  - per-cell art kind and stages by thirds of the effective cap;
  - the props on the middle cell of each kind;
  - a mirror match shows one kind.
- **Not headless:**
  - the looks: Michael, at every row marked **Gate: Michael**;
  - the phone frame time (the phone card);
  - income parity in play: AI-vs-AI in GitHub Actions only (P822); no session runs balance or
    timing runs.

## Rows
Production lines exclude tests, fixtures and art (CLAUDE.md).

**Gate: Michael** means Michael sees screenshots or the phone preview before merge:
- both orientations;
- zoom 0.75, 1.0 and 2.0;
- an own and an enemy factory, both facings that have doors;
- a docked tanker of each side;
- `reduced` on and off.

"lead" is a preview check with no look change.

| Id | Row | Owner | Depends | ~Lines | Tests / acceptance |
| --- | --- | --- | --- | --- | --- |
| P790 | **`SPAWNED` names its producer** (ADR 0060 §2): slot 6 = the factory's, refinery's or airfield's id, 0 otherwise; ADR 0007 §10 dated note | gameplay-dev | ADR 0060 accepted | ~25 | `tests/sim/test_spawned_producer.gd` (new); goldens unchanged; ~5 mutants; lead |
| P791 | **The drive-out (view only), cheapest visible win:** `ExitSlide.gd`; the `door` emitter on the two factories' models (art-director adds the two emitter lines, sheets regenerated, no frames); the rig slides from the doorway at its own speed, pick, ring and bars follow, orders blend; SOUTH facing only; `reduced` off; `exit_slots`/`exit_slide_max_ms` in `life_settings.tres`; `docs/HOW_TO_PLAY.md` row `units-exit` | touch-ux-dev (+ art-director: emitters) | P790 | ~200 | `tests/view/test_exit_slide.gd` (new); allocation scan; **Gate: Michael** |
| P792 | **Door elements in the view:** `BuildingDoors.gd`, parts `door`/`door_e`, one `Door` child hidden at rest, open/hold/close on match time, own pre-open from queue progress, enemy rig hidden while it opens, the `anim` rules (site, blackout, stage 2, ghosts); fixture sheets, no art | touch-ux-dev | P791 | ~250 | `tests/view/test_building_doors.gd` (new); lead |
| P793 | **Motor Hall gate (Facet, artgen SVG):** the slatted door as two leaves sliding apart into the walls (question 3), 3 frames, a mint guide strip inside; STYLE.md; `TODAY_*` | art-director | P792; atlas room (P742 if the row measures none) | ~0 + art | door pin in `test_renew_buildings.gd`, team share, KRITISK, atlas pins; **Gate: Michael** |
| P794 | **Heavy Yard gate (Ironward, ArtModel → artgen SVG now):** a segmented roll-up shutter into the lintel (question 3), 3 frames, a lit interior strip; STYLE.md; `TODAY_*` | art-director | P792; atlas room | ~0 + art | door pin in `test_fossil_buildings.gd`, team share, KRITISK, atlas pins; **Gate: Michael** |
| P795 | **Heavy Yard gate baked:** `bake_model.gd`'s `anim` path widened to door parts (`<id>_door_f<N>.png`); detail parts with a door `group` follow its poses (`BakeBuilding`); manifest; recolour crops | art-director | P794; P644a2 and the Ironward PNGs shipped | ~120 tools | manifest, `test_recolour_real_bakes.gd` crops, `prerender.sh --check` on the pinned image; **Gate: Michael** |
| P796 | **East gates (ADR 0033 A4):** `door_e` on both factories (a second door on the +x wall at the EAST exit cell, hull regenerated); the view picks by `Buildings.facing`; the slide for EAST | art-director (+ touch-ux-dev ~40) | P793, P794; question 5 | ~40 + art | door pins on both walls; slide test for EAST; atlas pins; **Gate: Michael** |
| P797 | *Conditional:* **jamb overlay**, the door frame drawn over the emerging tank, only if Michael finds the overlap wrong at P793/P794 | touch-ux-dev | P793, P794 | ~120 | sort and overlay tests; **Gate: Michael** |
| P800 | **Docking in the view:** `DockView.gd`; the `dock` emitters on both refineries' models; the snap to the bay, the side-on heading (or backing in, question 4), the blend-out; the cargo bar while docked (question 6); `reduced`; HOW_TO_PLAY `economy-unload` | touch-ux-dev (+ art-director: emitters) | P791 | ~220 | `tests/view/test_dock_view.gd` (new); allocation scan; **Gate: Michael** |
| P801 | **The arm sequence:** `BuildingDoors`' loop segment (swing out, connect, pump loop, release) driven by `DockView`; `pump_frame_ms` | touch-ux-dev | P792, P800 | ~120 | arm cases in `test_building_doors.gd` (20- and 18-tick UNLOADs); lead |
| P802 | **Oil Works arm (Ironward, artgen SVG):** an iron boom with a hose drop on the dock roof, a pump lamp on the boom; 5 frames (rest, swing x2, connected, pump lamp) | art-director | P801; atlas room | ~0 + art | dock pin, team share, KRITISK, atlas pins; **Gate: Michael** |
| P803 | **Lithium plant arm (Facet):** a white ceramic arm with a pale brine hose, the near pan's brine level shimmering in the pump frames | art-director | P801, P818 | ~0 + art | as P802; **Gate: Michael** |
| P804 | **Pumping effects:** the Oil Works' flare brighter (ADR 0059's flame branch) and the plant's pans steaming (its steam flipbook) while pumping; a per-building rate in `AirFx`; `reduced` off | touch-ux-dev | P801; ADR 0059 P764, P771 (merge after them; combined tree verified once) | ~80 | rate and reduced tests in `AirFx`'s suites; anchoring (ADR 0059 answer 6); **Gate: Michael** |
| P805 | **Oil Works arm baked** (Ironward PNG frames) | art-director | P795, P802 | ~0 + art | manifest, recolour crops; **Gate: Michael** |
| P806 | *Conditional (question 2 = longer):* **`dock_ticks` in the sim:** no payout for `dock_ticks` at the start and end of UNLOAD; `rules.tres`; arm timing follows | gameplay-dev | P801; Michael's answer | ~60 | `tests/sim/test_harvest_dock_ticks.gd`; ~6 mutants; goldens with harvesting under the next exception; balance in CI; lead |
| P807 | **East bays (ADR 0033 A4)** for the Oil Works and the lithium plant (`door_e` arms) | art-director | P802, P803; question 5 | ~0 + art | pins on both walls; atlas pins; **Gate: Michael** |
| P810 | **ADR 0060 and 0061 accepted** with Michael's answers; the lead's ROADMAP row; a note in the missions plan (mission maps keep even fields) | architect + lead | - | 0 | 1 docs lens |
| P811 | **Kinds derived, no behaviour:** `UnitDef.harvest_kind`, `type_harvest_kind`, `ore_kind`/`ore_mixed` at load (chequer; mirror and factionless rules), not hashed, `WorldShape` listing, snapshot and `PlayerView` copies | gameplay-dev | P810 | ~150 | `tests/sim/test_ore_kinds.gd` (new): exact halves on every shipped map, symmetry, mirror/factionless, not in the hash; no state golden moves; `defs_hash` pins named; ~5 mutants |
| P812 | **Harvest by kind, yields at 200 %:** the kind test in `_scan` and its callers, `apply_harvest` per kind, `ore_mixed_percent`/`ore_regrow_units` in `rules.tres`, effective values at load; `perf_bases` fields to 4 x 3 | gameplay-dev | P811 | ~180 | `tests/sim/test_harvest_kinds.gd`, `test_ore_yield.gd` (new); determinism, seat swap, mirror unchanged; goldens re-pinned under exception 31 and listed in the PR; ~10 mutants |
| P813 | **Input by kind:** `OrderRules.ore_within`/`near_field` and the tankers' HARVEST tap use the selected tankers' kinds | gameplay-dev | P811 | ~60 | `tests/input/` cases against `Harvest._scan`; lead |
| P814 | **AI site choice by kind:** `AiEconomy._orient` ranks own-kind cells only | ai-dev | P811 | ~40 | `tests/ai/test_ai_economy_kind.gd` (new), mirrored seats; AI-vs-AI in CI only |
| P815 | **Generator fairness:** presets 4 x 3, `MapCheck` refuses unequal kinds, `MapGen.VERSION` 6 | gameplay-dev | P811 | ~80 | mapgen digest test re-pinned for VERSION 6; fairness on the digest seeds |
| P816 | **Brine field art:** `fields/brine_{full,half,dry}.svg` and the brine intake prop (hand SVG); CREDITS rows; STYLE.md "Fields" | art-director | P810 (question 6 of ADR 0061) | ~0 + art | field art tests (`test_field_art.gd` extended); **Gate: Michael** |
| P817 | **Fields drawn per cell:** `FieldLayer` reads `ore_kind`, FOSSIL cells by `field_kinds`, LITHIUM cells as brine, two props a field; `GroundLayer` takes the effective cap from the snapshot | touch-ux-dev | P811, P816 | ~100 | `tests/view/test_field_layer.gd` cases; **Gate: Michael** (a cross and a mirror match at zoom 1) |
| P818 | **Lithium plant model** (`renew_refinery.tres`): stepped evaporation pans, salt stacks, battery-cell racks, glass hall, dock mouth kept | art-director | P810 | ~0 + art | team share, KRITISK, same-scene, dock pin, atlas pins; **Gate: Michael** |
| P819 | **Brine collector look** (`renew_tanker.tres`): milky brine in the glass tank, 16 directions | art-director | P810 | ~0 + art | readability and key-band gates (`test_unit_models.gd`, carrier art); **Gate: Michael** |
| P820 | **Names and texts:** the two display names (and dev-arena copies), the test pins, the sash width check, GDD, HOW_TO_PLAY, `how_to_play.tres` (line 479's stale bar text too), STYLE.md tables | gameplay-dev + lead | P810 (names), P812 (numbers) | ~20 + docs | data and name tests; 1 docs lens |
| P821 | *Conditional:* **own-cell hint**: the other kind's cells dimmed while only tankers are selected (touch-ui-rules) | touch-ux-dev | P817; ADR 0061 question 4 | ~80 | hint tests; **Gate: Michael** |
| P822 | **Income proof:** cross and mirror sets on the three maps in GitHub Actions; per-faction income against today's baseline; ADR 0033's top-share band; ROADMAP box | qa-engineer | P812, P814, P815 | ~40 | CI report; lead |

All rows are under about 400 production lines. A row that grows past that splits at its
named seam: P792 into the engine and the own pre-open; P812 into the scan and the yields.

## Order and lanes
The cheapest visible win ships first: P790 (tiny, invisible) → **P791**, a tank rolling out of
today's dark door with no new art.

- **Lane E (exit):** P790 → P791 → P792 → P793 and P794 in parallel → P796 → P795 (when P644a2
  ships) → P797 only if asked.
- **Lane D (dock):** P800 (after P791; it shares the offset pattern) → P801 (after P792) → P802 →
  P805 (after P795); P803 after P818; P804 after ADR 0059's P764 and P771; P807 after P802 and
  P803.
- **Lane L (lithium), parallel to E and D after P810:**
  - P811 → P812, then P813, P814 and P815 in parallel;
  - the art rows P816, P818 and P819 in parallel from P810;
  - P817 after P811 and P816; P820 after P812; P822 last.
- **Interactions:**
  - P791 and P800 both touch `UnitLayer.gd`'s rig placement: merge in that order, combined tree
    verified once.
  - P804 and ADR 0059's P764/P771 all touch `AirFx`: P804 merges after both.
  - P812 and any open sim row that pins goldens: verify the combined tree once before merging.
- **Critical path (visible):** P790 → P791 → P792 → P794 (Michael sees a gate) → P800 → P801 →
  P802 (Michael sees an unload).
- **Critical path (lithium):** P810 → P811 → P812 → P822.

## Landscape, portrait, zoom, reduced effects
- **Orientation:** world-space only, no UI. Nothing depends on the screen's shape. Help rows only.
- **Zoom:** the slide is about 40 px at zoom 1 and 80 px at zoom 2. Door frames soften at zoom 2
  like all buildings (ADR 0050 §6). The fields' chequer is 64 x 32 px a cell at zoom 1, 48 x 24 px
  at 0.75.
- **Reduced effects** removes the slide, the dock snap and turn, and the pumping boost. Doors,
  arms and field art stay: they carry state.

## Budget
- **Draw calls:** +0. Regions of the sorted page; no material, no modulate. ADR 0059's 20 / 21 / 27
  stand.
- **Atlas:** +60 to +160 rows estimated on the cross page for all door and arm elements (P279's two
  8-frame loops cost +46 to +67). Every art row measures and pins its rows. `main` has 816 rows left
  (`TODAY_CROSS` 2768, `test_iso_atlas_budget.gd:146`), but with PR #790's relief band about 48 are
  left (ADR 0059 Context), so the art rows wait for P742 unless their measurement shows room.
- **Per tick and frame:**
  - slides: at most `exit_slots`;
  - docks: harvester rows times a few cached bay points;
  - doors: one compare per door building;
  - kinds: one byte compare per scanned cell;
  - none allocate per frame.

## Risks
- **Hidden walls.** NORTH- and WEST-facing factories (the bottom-right seat) show no gate, and
  their units appear behind the building as today. If Michael plays that seat he sees nothing new.
  The fix (a view per facing) stays rejected for the page budget.
- **Shots at a sliding tank** land at the sim position, up to 1.1 tiles ahead, for up to about one
  second.
- **The atlas is nearly full** with the relief band. The art rows are gated on measurement and on
  P742.
- **The Ironward PNG path (P644a2) is not merged.** Ironward gets SVG gate frames first; the baked
  frames follow in P795/P805. The bake's detail parts do not follow `anim` poses today
  (ADR 0053's P644c note); P795 adds that for door groups.
- **The unload is short** (1.2-1.3 s). The arm sequence is brisk; a longer one is a balance
  decision (P806).
- **Lithium:**
  - every cross-match golden with harvesting moves once (P812);
  - the AI's nightly balance numbers shift and must be re-baselined in CI;
  - generated map codes of VERSION 5 stop working (none in players' hands; P698 has not shipped).
- **Readability of the chequer:** if the black and white cells read as noise at zoom 0.75, P821's
  hint or a larger block pattern (a new ADR note) is the fallback.
- **Pitfalls:**
  - every `data/**` merge starts `balance.yml`;
  - `IsoAtlas._collect_sheet` errors on an unknown `_f<K>` part, so the art rows depend on P792;
  - `GroundLayer.gd:266` reads the cap from the rules, not the snapshot (fixed in P817);
  - `how_to_play.tres:479` contradicts UF1 today (fixed in P820).

## Questions for Michael
1. **Drive-out:** B, view-only (recommended: about 4 small rows, no rule change, you can order the
   tank at once), or A, real in the rules (about 6-8 rows with C++ twins, the tank is yours about
   one second later, and every test baseline moves)?
2. **Unload time:** keep today's 1.3 s and fit the arm into it (recommended), or about 2.5-3 s with
   no pay during connect and release?
   - Cost at a 6-tile trip: an Ironward trip is about 247 ticks (60 mining, 164 driving, 21 at the
     dock), so 8 more ticks is about 3 % less income. A Facet trip is about 203 ticks, so about 4 %
     less.
   - That is a balance number for `data/rules.tres`.
3. **Gate style:** Ironward a segmented roll-up shutter (recommended) or two swing leaves; Facet
   slatted leaves sliding apart into the walls (recommended) or slats that rise.
4. **Unload look:** parked side-on with a swinging arm dropping a hose onto the tank top
   (recommended: like a real loading rack, fits 1.3 s), or reversing into the bay and coupling at
   the back (needs question 2's longer time)?
5. **East doors:** draw the second door on the east wall now for factories and refineries
   (recommended; you said yes in ADR 0033 but it was never drawn)? North and west stay hidden.
6. **Cargo bar while docked:** show your own tanker's bar while it unloads, so you see it drain
   (recommended), or only while selected, as today?
7. **Names (part 3):**
   - Facet's refinery: **Salt Hall** (recommended), Brine Works or Cell Works?
   - Its tanker: **Brine Runner** (recommended), Brinecar or Salt Runner?
8. **Mirror matches:** in Ironward against Ironward, or Facet against Facet, every cell is that
   side's kind and the numbers are today's (recommended; decided from the match's sides at the
   start, so replays repeat it)? Or keep the chequer, with half of every field useless?
9. **Field pattern:** a chequer of single cells (recommended: exact on all three maps, equal walking)
   or something else?
10. **Contested fields:** each side mines only its own half, so a field can no longer be emptied to
    starve the enemy. Is that what you want?
11. **Hint:** no extra marking at first (recommended), or dim the other side's cells while you have
    tankers selected?
12. **Lithium look:** salt pans with white crust and pale blue-green brine beside the oil pools; the
    plant with stepped pans, salt stacks and battery racks; the collector's milky tank. You see
    screenshots before each art row merges.
