# Plan: the factory gate and real drive-out, the tanker's unload, and lithium for Facet

Date: 2026-11-29. Author: architect, on branch `claude/exit-unload-plan` (base `main` at 23ad621b).
Rows P791-P823. P790-P899 were unused on `main` and on every remote branch (checked with
`git grep` over `docs/`). P790 and P806 are retired by Michael's answers.

Decisions:
- `docs/adr/0060-production-exit-and-dock-unload.md`, **accepted 2026-11-29** (parts 1 and 2);
- `docs/adr/0061-oil-and-lithium-fields.md`, **accepted 2026-11-29** (part 3).

Michael's answers are recorded in each ADR. Both fit ADR 0059 (realistic FX, accepted, on
`claude/fx-plan`, rows P750-P781): match clock, no added draw call, and its flame and steam hosts
for the pumping effects (ADR 0060 §11).

Michael's requests (2026-11-29, translated; relayed by the lead):
- "Add an animation for when you've bought a tank: the gate in the building opens and the tank
  drives out of the building. And when the harvester delivers oil there should also be an
  animation that makes it more realistic."
- Part 3, "Same fields, lithium", refined the same day: "each resource area mixes oil cells and
  lithium-brine cells, so both factions still fight over the same areas"; Facet's refinery becomes
  a lithium plant and its tanker a brine collector.

## Michael's answers in short (2026-11-29)
1. **Drive-out: real in the sim (A).**
2. **Unload: keep 1.3 s** (P806 retired).
3. **Gates:** a roller shutter (Ironward), sliding slats (Facet).
4. **Unload:** side-on, with an arm and a hose.
5. **East doors: yes, now.**
6. **Cargo bar: unchanged** (UF1); `how_to_play.tres:479` is fixed to match.
7. **Names: Salt Hall and Brine Runner.** Name screen: done 2026-11-29 by web search, as ADR 0032 did; no hit. See Still open.
8. **Mirror matches:** every cell is the shared kind.
9. **Pattern:** the single-cell chequer. *Amended 2026-11-30 (Michael: "larger clumps instead",
   then "the chessboard is fine, just bigger"): a block chequer of 2 x 2 squares on the map's grid
   (ADR 0061 §2, as amended).*
10. **Contested fields:** that they cannot be emptied to starve the enemy is OK.
11. **Hint:** none at first (P821 conditional).
12. **Lithium look:** screenshots before each art row.

## Goal
1. **Drive-out (real).** A bought vehicle is born inside its factory's doorway after the gate has
   opened, drives out in the sim, and takes orders once it is out. An order given meanwhile waits.
   Both factions, every facing. The gate is drawn on the two walls the camera sees.
2. **Unload.** A tanker parks side-on in its refinery's bay. An arm swings over and lowers a hose,
   the load is pumped (a working light, a pulse in the hose, the flare or vapour), and the arm lifts
   as it drives off, all inside today's 20 or 18 UNLOAD ticks. Ironward pumps oil; Facet pumps brine
   into the Salt Hall's pans.
3. **Lithium.** Every field mixes oil cells and lithium-brine cells in a chequer (of 2 x 2
   squares since 2026-11-30). Each side's
   tankers take only their kind, and income per field equals today's. Facet's refinery and tanker
   become the Salt Hall and the Brine Runner, with a lithium look.

Hard rules kept:
- integer, deterministic sim;
- Commands the only input (orders to a leaving unit are deferred through the existing order
  columns);
- every number in `data/*.tres`;
- 150 units at 60 fps: no new draw call, no per-frame allocation, per-tick work of one compare per
  row.

**ROADMAP:** Phase 5 polish. The lead adds one row in the P810 PR: "Factory gate, real drive-out,
dock unload (ADR 0060) and oil/lithium fields (ADR 0061), Michael's look check per row".

**Scope guard** (to the lead's follow-up list, not these rows):
- squads leaving barracks (no door depth) and aircraft lifting off pads;
- doors on the hidden north and west walls (a view per facing);
- a terrain-bake version of the brine stages;
- sound for gates and pumps;
- Facet buildings in 3D (P659).

## Today, in one table (citations in the ADRs' Context)
| Topic | Today on `main` |
| --- | --- |
| Spawn tick | PRODUCTION of step T (`game/sim/Sim.gd:104`); the first Command that can name the unit is applied in step T+1's COMMANDS (`Sim.gd:48-54`) |
| Spawn tile | the exit `(1, 3)` turned to the facing (`ProductionSpawn.gd:16-21`, `Buildings.gd:28-62`), else the next open ring tile (`ProductionSpawn.gd:111-134`); a closed ring or the caps hold the item at 100 % (`Production.gd:98-104`) |
| Footprint | cost 0 for every class (`Buildings.gd:83`, `:118`); `line_clear` tests the start tile (`FixedMath.gd:94-130`); INTEGRATE tests the destination only (`Movement.gd:319-325`, `:487-498`) |
| Kernels | FLOW, TARGETING, SEPARATION, INTEGRATE, FOG (C++ + GDScript twins); INTENTS, PRODUCTION, ECONOMY, COMMANDS GDScript only |
| State | `STATE_FORMAT` 8 (`World.gd:80`); `KNOWN_FORMATS` 1-8 (`native/sim_kernels/sanitizer/dump.h:33`) |
| Exceptions | 10 = hash layout (`docs/plans/2026-10-11-phase-2.md:482-495`); 3 = arena run; 30 the last on `main`; 31 = P812 (this plan); **32 = the drive-out (this plan)** |
| Heavy Yard (Ironward) | artgen SVG in game; bake tool and approved look on `main` (P644b/P644c), PNG path P644a2 not merged; one door box on +y at y 0.86 (`vehicle_factory.tres:24`) |
| Motor Hall (Facet) | artgen SVG; slat door on +y at 0.955-0.99 (`renew_factory.tres:40-44`) |
| Building animation | one `anim` loop (`BuildingLayer.gd:29-34`, `:758-790`); no one-shot element |
| Second door | ADR 0033 A4 answered yes, never drawn (P195c-2 unmerged) |
| Unload | 20 ticks (1.33 s) Ironward, 18 (1.2 s) Facet (`Harvest.gd:115-146`) |
| Cargo bar (UF1) | own tanker, only while selected (`TankerCargo.gd:13`) |
| Fields | terrain `ore`; 20 units a cell, +1 per 150 ticks to 20 (`rules.tres:23-25`, `Harvest.gd:187-195`); any harvester takes any cell (`Harvest.gd:244-275`) |

## Affected modules
| Area | Files | Rows |
| --- | --- | --- |
| Exit state | `game/sim/World.gd` (`STATE_FORMAT`), `WorldShape.gd` (`ROW_ARRAYS`), `WorldRows.gd`, `game/core/MatchSnapshot.gd` (COPIED), `native/sim_kernels/sanitizer/dump.h` (`KNOWN_FORMATS`); the format number is the next free one (9, or 10 after ADR 0056's P701) | P791 |
| Exit spawn | `game/sim/ProductionSpawn.gd`, `Production.gd` (door timer, hold), `game/sim/defs/BuildingDef.gd` (`door_depth_milli`), `RulesDef` (`exit_wait_ticks`, `exit_max_ticks`), `Carry.gd`, `Mines.gd`, `Repair.gd` (skip leaving rows) | P792 |
| Exit movement | `game/sim/Movement.gd` (`run`: exit intents; `integrate`: the twin), `native/sim_kernels/src/core/integrate.cpp`, `src/bind/kernel_integrate.cpp`, `src/bind/world_access.h`, `sanitizer/integrate_cases.cpp` | P793 |
| Exit combat | `game/sim/Targeting.gd` (the twin), `native/sim_kernels/src/core/targeting.cpp`, `src/bind/kernel_targeting.cpp`, `sanitizer/targeting_cases.cpp` | P794 |
| Placement | `game/sim/Placement.gd` (OCCUPIED over any exit or dock tile) | P795 |
| Turned on | `data/units/vehicle_factory.tres`, `renew_factory.tres`, `data/rules.tres`, the pins of exception 32, `docs/HOW_TO_PLAY.md` | P796 |
| Doors (view) | new `game/view/BuildingDoors.gd`; `BuildingLayer.gd`; `IsoSheetDef`/`IsoAtlas` (parts `door`, `door_e`) | P797, P809, P801 |
| Dock (view) | new `game/view/DockView.gd`; `UnitLayer.gd` (offset and heading while docked) | P800 |
| Pumping FX | `AirFx.gd` (a per-building rate), after ADR 0059's P764/P771 | P804 |
| Art models | `assets/art/models/fossil/{vehicle_factory,refinery}.tres`, `assets/art/models/renew/{renew_factory,renew_refinery,renew_tanker}.tres`, STYLE.md | P798, P799, P802, P803, P807, P809, P818, P819 |
| Bake | `tools/prerender/bake_model.gd`, `BakeBuilding.gd` (door parts; detail parts follow a door `group`) | P805, P808 |
| Kinds (sim) | `UnitDef.gd`, `World.gd`, `WorldLoad.gd`, `WorldShape.gd`, `Harvest.gd`, `PlayerView.gd`, `MatchSnapshot.gd`, `data/rules.tres`, `data/units/{harvester,renew_tanker}.tres` | P811, P812 |
| Input | `game/input/OrderRules.gd`, `PlayerController.gd` | P813 |
| AI | `game/ai/AiEconomy.gd` (`_orient`) | P814 |
| Generator | `data/mapgen/*.tres`, `game/sim/mapgen/MapCheck.gd`, `MapGen.gd` | P815 |
| Fields (view and art) | `game/view/FieldLayer.gd`, `GroundLayer.gd:266`, `GroundAtlas.gd`, `assets/art/svg/fields/brine_*.svg` | P816, P817 |
| Texts | `docs/GDD.md`, `docs/HOW_TO_PLAY.md`, `data/help/how_to_play.tres`, display names, test pins | P820 |

## Command and data changes
- **No new Command type.** Commands to a leaving unit are accepted and deferred: they write its
  order columns, and nothing acts on them until release (ADR 0060 §4).
- **The input layer and the AI need no change.** Tap, box select and double-tap include leaving
  units.
- **State (P791):** row columns `exit_left` and `exit_dir`, hashed, snapshot-copied.
  `STATE_FORMAT` + 1 (9, or 10 if ADR 0056's P701 takes 9 first); `KNOWN_FORMATS` gains it.
- **Sim data:**
  - P792/P796: `BuildingDef.door_depth_milli`: Heavy Yard 1140, Motor Hall 1000, all others 0.
  - P792/P796: `rules.tres` `exit_wait_ticks` 4 and `exit_max_ticks` 30.
  - P811/P812: `UnitDef.harvest_kind`; `rules.tres` `ore_mixed_percent` 200 and `ore_regrow_units`
    1.
  - P811 (amended 2026-11-30): `rules.tres` `ore_square_cells` 2 (`RULE_SCALARS`), the block
    chequer's square side (name confirmed by the lead, 2026-11-30).
  - P815: `data/mapgen/*.tres` `ore_w` 4, `ore_h` 3.
- **Derived, not hashed (P811):** `ore_kind` and `ore_mixed`. The snapshot carries them and the
  effective `ore_cell_max`.
- **View data** (`data/life_settings.tres`; not in `defs_hash`, but any `data/**` merge starts
  `balance.yml`):
  - P797: `door_close_ms` 300 and `door_hold_max_ms` 2000;
  - P800: `dock_view_milli` 600 and `dock_settle_ms` 200;
  - P801: `pump_frame_ms` 180.

  These are starting points for Michael's gates.
- **Art data:** `dock` emitters in the refineries' ArtModels (bay points; artgen carries them into
  `emitter_points`), and the `door`/`door_e` frame parts.
- **P820:** the display names Salt Hall and Brine Runner.
- **MapGen `VERSION` 8** (P815; P694c, #799, took 6 and the rock pockets, #807, take 7).

## Test plan (what is proven headless)
- **Exit state (P791):**
  - the columns are in `ROW_ARRAYS` and the hash, default 0, compacted with the rows, copied into
    the snapshot;
  - `STATE_FORMAT` + 1 (9, or 10 if ADR 0056's P701 takes 9 first) and `KNOWN_FORMATS`.
- **Exit spawn (P792, on fixture data with a depth):**
  - the gate wait, then the birth at `n x speed` behind the exit tile with `exit_left = n` and
    `exit_dir` turned for all four facings;
  - the hold while the producer's timer runs or a leaving row stands in its footprint;
  - a queue of three finished units leaves one per cycle;
  - a closed exit tile falls back to today's ring walk with no drive-out;
  - a producer with depth 0 (barracks, refinery free tanker, airfield) is unchanged;
  - deferred orders: a MOVE, a STOP, an ATTACK, a rally and a harvester's SEEK given during the
    drive all take effect from the exit tile at release;
  - `Carry`, `Mines.lay` and `Repair` skip leaving rows.
- **Exit movement (P793):**
  - n steps land exactly on the exit tile's centre;
  - no push on the leaving row, while the others take their half;
  - no destination test inside the footprint, and the last step tested;
  - no arrival or field upkeep while leaving;
  - lockstep twin against kernel on scripted drive-outs (`tests/sim/native/`);
  - the sanitizer cases (CI only).
- **Exit combat (P794):** a leaving unit is targeted and hit but never acquires or fires; no HOLD
  or CHASE writes; lockstep and sanitizer cases.
- **Placement (P795):**
  - OCCUPIED for a footprint over any building's turned exit or dock tile, any owner, all four
    facings;
  - `PlayerView.placement` agrees;
  - the dock livelock case of the Phase 4 notes no longer arises.
- **Turned on (P796):**
  - two runs give the same hash;
  - a seat-swap pair gives mirrored drive-outs;
  - the totals of ADR 0060 §3's table, from data;
  - exception 32's re-pins;
  - the arena run unchanged.
- **Doors (P797, P801):**
  - opening frames follow the producer's `exit_left` and `alpha`;
  - hold while a leaving row is inside, close after;
  - the arm sequence against scripted 20- and 18-tick UNLOADs;
  - a site, `offline_until` and stage 2 hide the door; ghosts show none;
  - an enemy's door moves only on a seen tile;
  - a pause freezes it; no allocation per frame (the `test_effects_layer_frames.gd` scan pattern).
- **Dock (P800):**
  - the docked rule (own: UNLOAD and `home`; others: still within `dock_view_milli` of their own
    owner's bay);
  - the snap bound, side-on heading and blend-out;
  - `reduced`;
  - the cargo bar unchanged.
- **Art rows:**
  - the door, bay or arm in the exit or dock cell's column on its wall (the pins of
    `tests/art/test_fossil_buildings.gd:316` and `tests/art/test_renew_buildings.gd:312-335`,
    extended to `door_e`);
  - the door plane against `door_depth_milli`;
  - team share and KRITISK; the same-scene audit;
  - `TODAY_*` in `tests/view/test_iso_atlas_budget.gd` under 3584;
  - bake rows: the manifest and the recolour crops.
- **Kinds and part 3 (P811-P817):** as ADR 0061 §10 and the rows below.
- **Not headless:**
  - the looks: Michael, at every row marked **Gate: Michael**;
  - the phone frame time (the phone card);
  - the AI's balance: GitHub Actions only (P796's baseline, P822). No session runs balance or
    timing runs.

## Exceptions for re-pins
- **Exception 10** (Phase 2 plan): P791's layout change re-pins `golden_hex` in
  `data/dev/perf_gate.tres`, `TICK_0_SEED_1` in `tests/sim/test_world_hash.gd`, the
  `STATE_FORMAT` pin in `tests/sim/test_world_v1.gd`, and `KNOWN_FORMATS` in
  `native/sim_kernels/sanitizer/dump.h`.
- **Exception 31 (this plan, ADR 0061):** P812 re-pins the cross-match trajectories with harvesting.
- **Exception 32 (this plan, ADR 0060 §7).** P791 (layout) and P796 (trajectories) re-pin, with a
  note in the PR that says why:
  - every state-hash pin outside exception 10's list: `bases_golden_hex` and `air_golden_hex` in
    `data/dev/perf_gate.tres`, `GOLDEN_HASH` and `GOLDEN_TICKS` in
    `tests/ui/tutorial/test_guide_view_only.gd`, the smoke-run pins, and the replay and resume
    fixtures that pin a hash;
  - the AI baselines (the balance harness's baseline set, `scripts/ci/balance-plan.sh`), re-run in
    GitHub Actions only.
  - Exception 3's arena pins do not move (`perf_arena` has no producer). If they do, the row stops
    and asks.
- **Order of merges.** P812 and P796 both move trajectories. Whichever merges second re-pins on top
  of the first, under its own exception, with the combined tree verified once.

## Rows
Production lines exclude tests, fixtures and art (CLAUDE.md). Every sim row gets mutation testing
(`game/sim/` and `native/`, at most about 10 chosen mutants) and the `rts-sim-conventions` "Native
kernels" checklist where it touches `native/`.

**Gate: Michael** means Michael sees screenshots or the phone preview before merge:
- both orientations;
- zoom 0.75, 1.0 and 2.0;
- own and enemy factories facing south and east;
- a docked tanker of each side;
- `reduced` on and off.

"lead" is a preview check with no look change.

| Id | Row | Owner | Depends | ~Lines | Tests / mutants / acceptance |
| --- | --- | --- | --- | --- | --- |
| P790 | *Retired 2026-11-29 (answer 1: A). The view-only design's `SPAWNED` producer id is not needed: the gate reads `exit_left`* | - | - | 0 | - |
| P791 | **Done (#817).** **Exit state:** row columns `exit_left` and `exit_dir` (always 0 for now), `ROW_ARRAYS`, compaction, snapshot COPIED, the next `STATE_FORMAT` (9, or 10 after P701) and `KNOWN_FORMATS`; ADR 0012 §3 note | gameplay-dev | P810 | ~70 | `tests/sim/test_exit_state.gd` (new); re-pins under exceptions 10 and 32 (listed in the PR); ~3 mutants (column not hashed, not copied, non-zero default) |
| P792 | **Done (#826).** **Exit spawn, door timer, hold and deferral:** `door_depth_milli` (data, all 0), `exit_wait_ticks`/`exit_max_ticks` (rules), the producer's gate timer, the birth at `n x speed`, the hold, the closed-door fallback, `Carry`/`Mines.lay`/`Repair` skips; dormant with depth 0 | gameplay-dev | P791, P793 | ~230 | `tests/sim/test_exit_spawn.gd` (new, fixture depths): facings, queue of three, fallback, deferred MOVE/STOP/ATTACK/rally/SEEK, skips; data test for `exit_max_ticks`; no golden moves; ~8 mutants (ADR 0060 §7) |
| P793 | **Done (#822).** **Exit movement, INTENTS + INTEGRATE kernel and twin:** `Movement.run` exit intents and the decrement; `Movement.integrate` and `integrate.cpp` skip the push, the destination test, arrival and field upkeep while `exit_left > 0`; `world_access.h` borrows `exit_left`; sanitizer cases | gameplay-dev | P791 | ~200 (C++ ~130) | `tests/sim/test_exit_movement.gd` (new, hand-set `exit_left`); lockstep in `tests/sim/native/`; sanitizer `integrate_cases.cpp` (CI); no golden moves; ~8 mutants in twin and kernel |
| P794 | **Done (#825).** **Exit combat, TARGETING kernel and twin:** leaving rows are no shooters (no acquisition, no ATTACK lock, no HOLD/CHASE writes) and stay targets | gameplay-dev | P791 (beside P793) | ~110 (C++ ~70) | `tests/sim/test_exit_targeting.gd` (new); lockstep; sanitizer `targeting_cases.cpp`; no golden moves; ~4 mutants |
| P795 | **Done (#812).** **Exit and dock tiles stay clear:** Placement answers OCCUPIED for a footprint over any building's turned exit or dock tile (any owner); ADR 0017 §2 note | gameplay-dev | P810 | ~60 | `tests/sim/test_placement.gd` cases, `PlayerView.placement` agreement; re-pin under exception 32 only if an AI placement moves (listed); ~4 mutants |
| P796 | **Done (#834).** **Drive-out on:** `door_depth_milli` 1140 (Heavy Yard) and 1000 (Motor Hall); trajectory re-pins under exception 32; AI baseline re-run in Actions; HOW_TO_PLAY row `units-exit` ("rolls out of its gate first; an order you give meanwhile waits") | gameplay-dev | P792, P793, P794, P795 | ~10 + pins | determinism (two runs), seat-swap pair, ADR 0060 §3 totals; arena unchanged; ~2 mutants (depth 0, wait 0); lead (phone preview: a tank leaves, an order given during the drive) |
| P797 | **Done (#821).** **Door elements in the view:** `BuildingDoors.gd`, parts `door`/`door_e`, one `Door` child hidden at rest, the opening driven by the producer's `exit_left`, hold while a leaving row is inside, close on match time; the `anim` rules; fixture sheets, no art | touch-ux-dev | P791 | ~200 | `tests/view/test_building_doors.gd` (new); allocation scan; lead |
| P798 | **Done (#945).** **Motor Hall sliding-slat gate (Facet, artgen SVG):** the titanium slats as two leaves sliding apart into the walls, 3 frames, a mint guide strip inside; the door plane at `door_depth_milli`; STYLE.md; `TODAY_*` | art-director | P797; atlas room (P742 if the row measures none) | ~0 + art | door and depth pins in `test_renew_buildings.gd`, team share, KRITISK, atlas pins; **Gate: Michael** |
| P799 | **Done as the baked P799b (#952).** **Heavy Yard roller shutter (Ironward, ArtModel → artgen SVG now):** a segmented shutter rolling up into the drum under the lintel, 3 frames, a lit interior strip; door plane pin; STYLE.md; `TODAY_*` | art-director | P797; atlas room | ~0 + art | door and depth pins in `test_fossil_buildings.gd`, team share, KRITISK, atlas pins; **Gate: Michael** |
| P800 | **Done (#840).** **Docking in the view:** `DockView.gd`; the `dock` emitters on both refineries' models; snap to the bay (at most `dock_view_milli`), side-on heading, blend-out; `reduced`; cargo bar unchanged; HOW_TO_PLAY `economy-unload` | touch-ux-dev (+ art-director: emitters) | P810 | ~200 | `tests/view/test_dock_view.gd` (new); allocation scan; **Gate: Michael** |
| P801 | **Done (#946, P801b #958).** **The arm sequence:** `BuildingDoors`' loop segment (swing out, connect, pump loop, release) driven by `DockView`; `pump_frame_ms` | touch-ux-dev | P797, P800 | ~120 | arm cases in `test_building_doors.gd` (20- and 18-tick UNLOADs); lead |
| P802 | **Superseded by P805 (#998, 2026-12-01):** the arm went straight into the baked `refinery` model (door frames f0-f4), with no artgen SVG step. Was: **Oil Works arm (Ironward, artgen SVG):** an iron boom with a hose drop on the dock roof, a pump lamp; 5 frames (rest, swing x2, connected, pump lamp) | art-director | P801; atlas room | ~0 + art | dock pin, team share, KRITISK, atlas pins; **Gate: Michael** |
| P803 | **Done (#1216).** **Baked as P805 (note 2026-12-15, queue audit row 59):** the arm is the `door` part of the `renew_refinery` model, five pre-rendered frames `renew_refinery_door_f0-f4.png` via `tools/prerender` (ADR 0053), with no artgen SVG step; the pans' brine shimmer is left to P804's steam (a `door` prim lies on the +y side, ADR 0060 section 8). Was: **Salt Hall arm (Facet):** a white ceramic arm with a pale brine hose; the near pan's brine level shimmering in the pump frames | art-director | P801, P818 | ~0 + art | as P802; **Gate: Michael** |
| P804 | **Done (#1193).** **Pumping effects:** the Oil Works' flare brighter (ADR 0059's flame branch) and the Salt Hall's pans steaming (its steam flipbook) while pumping; a per-building rate in `AirFx`; `reduced` off | touch-ux-dev | P801; ADR 0059 P764, P771 (merge after them; combined tree verified once) | ~80 | rate and reduced tests in `AirFx`'s suites; anchoring (ADR 0059 answer 6); **Gate: Michael** |
| P805 | **Done (#998; Michael ok 2026-12-01).** **Oil Works arm baked** (Ironward PNG frames) | art-director | P808, P802 | ~0 + art | manifest, recolour crops; **Gate: Michael** |
| P806 | *Retired 2026-11-29 (answer 2: keep 1.3 s; no `dock_ticks`)* | - | - | 0 | - |
| P807 | **Done (#1257; Michael ok 2026-12-16).** **East bays (answer 5)** for the Oil Works and the Salt Hall (`door_e` arms, second bay on the +x wall) | art-director (+ touch-ux-dev: facing pick in `DockView`, ~20) | P802, P803 | ~20 + art | pins on both walls; atlas pins; **Gate: Michael** |
| P808 | **Done in P799b (#952):** the bake renders door parts like `anim` (`<id>_door_f<N>.png`). Was: **Heavy Yard shutter baked:** `bake_model.gd`'s `anim` path widened to door parts (`<id>_door_f<N>.png`); detail parts with a door `group` follow its poses; manifest; recolour crops | art-director | P799; P644a2 and the Ironward PNGs shipped | ~120 tools | manifest, `test_recolour_real_bakes.gd` crops, `prerender.sh --check` on the pinned image; **Gate: Michael** |
| P809 | **Done (P809a #987, P809b #994).** **East gates (answer 5):** `door_e` on both factories (the second door on the +x wall at the EAST exit cell, hull regenerated); the view picks by `Buildings.facing` | art-director (+ touch-ux-dev ~30) | P798, P799 | ~30 + art | door and depth pins on both walls; EAST case in `test_building_doors.gd`; atlas pins; **Gate: Michael** |
| P810 | **ADRs 0060 and 0061 accepted** (done 2026-11-29, this revision): the dated notes in the amended ADRs (0008 §4, 0012 §3, 0013 §5, 0017 §2 and §5, 0018 §2-§5, 0023 §11, 0027 §1, 0033 §3, 0055 §12), the lead's ROADMAP row, the missions-plan note (even fields) | architect + lead | - | 0 | 1 docs lens |
| P811 | **Done (#810).** **Kinds derived, no behaviour:** `UnitDef.harvest_kind`, `type_harvest_kind`, `ore_kind`/`ore_mixed` at load (block chequer `(col / S + row / S) % 2`, `S` = `rules.tres` `ore_square_cells` 2, ADR 0061 §2 as amended 2026-11-30; mirror and factionless rules unchanged), not hashed, `WorldShape` listing, snapshot and `PlayerView` copies. PR #810 (69e528fb, the chequer) takes the amendment as one more commit: the rule scalar and one expression in `derive_ore_kinds` | gameplay-dev | P810 | ~160 | `tests/sim/test_ore_kinds.gd` (new): each cell's kind is the block parity; every field of the five player maps splits exactly (field sizes as today); every map meets its symmetry's size condition (`W % S`, `H % S`, `W/S + H/S` even; transpose any size) and 0 mirrored cells change kind; every field has a square edge inside it; mirror and factionless rules; `defs_hash` pins named (moved by `harvest_kind` and `ore_square_cells`); no state golden moves; ~6 mutants (`S` forced to 1, the division on `col` only, the sense flipped, `ore_mixed` forced) |
| P812 | **Done (#865).** **Harvest by kind, yields at 200 %:** the kind test in `_scan` and its callers, `apply_harvest` per kind, `ore_mixed_percent`/`ore_regrow_units`, effective values at load; `perf_bases` fields to 4 x 3 at columns 2-5, 8-11, 42-45 and 48-51 (6/6 each under the block chequer; kinds kept under the map's left-right mirror, 27 squares across) | gameplay-dev | P811 | ~180 | `tests/sim/test_harvest_kinds.gd`, `test_ore_yield.gd` (new); the "both kinds within one tile" spot is a square edge (a 4 x 3 field at an even start column: between its 2nd and 3rd columns); per-field own stock equals today's whole-field stock (exact halves per field, never per map only); determinism, seat swap, mirror unchanged; re-pins under exception 31 (listed): the cross-match goldens move to the block chequer's trajectories, so any pins prepared under the chequer are recomputed; mirror-match goldens do not move; ~10 mutants |
| P813 | **Done (#863).** **Input by kind:** `OrderRules.ore_within`/`near_field` and the tankers' HARVEST tap use the selected tankers' kinds | gameplay-dev | P811 | ~60 | `tests/input/` cases against `Harvest._scan`; lead |
| P814 | **Done (#864; P814b #943, later replaced by P827 #1005).** **AI site choice by kind:** `AiEconomy._orient` ranks own-kind cells only | ai-dev | P811 | ~40 | `tests/ai/test_ai_economy_kind.gd` (new), mirrored seats; AI-vs-AI in CI only |
| P815 | **Done (#870).** **Generator fairness:** presets 4 x 3 (a side of 4 splits exactly at any position under the block chequer, so no other field change), `MapCheck` refuses unequal kinds (a guard), `MapGen.VERSION` 8; snap a field's 4-long side to an odd start tile (`D = 0` from a start outside the 4-long span, `|D| <= 2` inside it; a different draw; the lead, 2026-11-30) | gameplay-dev | P811 | ~80 | mapgen digest test re-pinned for VERSION 8; on the digest seeds: exact halves per field, and per field from each start `D = 0` when the start's centre lies outside the field's 4-long span and `|D| <= 2` when inside (the odd snap; ADR 0061 §2's metric); data tests: `ore_w` or `ore_h` a multiple of `2 x ore_square_cells`, sizes 48/56/64 meet the symmetry condition; ~4 mutants |
| P816 | **Done in P817 (#877):** the brine field art landed with the per-cell fields; P816 has no PR of its own. Was: **Brine field art:** `fields/brine_{full,half,dry}.svg` and the brine intake prop (hand SVG); CREDITS rows; STYLE.md "Fields" | art-director | P810 | ~0 + art | `test_field_art.gd` extended; **Gate: Michael** (screenshots) |
| P817 | **Done (#877).** **Fields drawn per cell:** `FieldLayer` reads `ore_kind`, FOSSIL cells by `field_kinds`, LITHIUM cells as brine, two props a field (the wellhead on the FOSSIL cell and the intake on the LITHIUM cell nearest the field's centre, ties to the lowest index); `GroundLayer` takes the effective cap from the snapshot. Unchanged by the block chequer: the squares come from `ore_kind` | touch-ux-dev | P811, P816 | ~100 | `tests/view/test_field_layer.gd` cases (a 4 x 3 field draws `OOLL / OOLL / LLOO` at an even start); **Gate: Michael** (a cross and a mirror match at zoom 0.75 and 1: 2 x 2 squares, 128 x 64 px at zoom 1) |
| P818 | **Done (#963; Michael ok 2026-12-01).** **Salt Hall model** (`renew_refinery.tres`): stepped evaporation pans, salt stacks, battery-cell racks, glass hall, dock mouth kept | art-director | P810 | ~0 + art | team share, KRITISK, same-scene, dock pin, atlas pins; **Gate: Michael** (screenshots) |
| P819 | **Done (#815).** **Brine Runner look** (`renew_tanker.tres`): milky brine in the glass tank, 16 directions | art-director | P810 | ~0 + art | readability and key-band gates (`test_unit_models.gd`, carrier art); **Gate: Michael** (screenshots) |
| P820 | **Done (#948).** **Names and texts:** "Salt Hall" and "Brine Runner" in `data/units/renew_refinery.tres:10`, `renew_tanker.tres:8` and the dev-arena copies (names screened 2026-11-29, no hit); the test pins; ADR 0032's sash width; GDD, HOW_TO_PLAY, `how_to_play.tres` (line 479 rewritten to UF1: only your own selected tanker shows its bar), STYLE.md tables | gameplay-dev + lead | P810; P812 (numbers) | ~20 + docs | data and name tests; 1 docs lens |
| P821 | *Withdrawn 2026-12-01 (P824 note below).* *Conditional (answer 11):* **own-cell hint**, the other kind's cells dimmed while only tankers are selected, only if P817's gate asks for it | touch-ux-dev | P817 | ~80 | hint tests; **Gate: Michael** |
| P822 | **Closed 2026-12-10 (#1152; no seat income gap).** **Income proof:** cross and mirror sets on the three maps in GitHub Actions; per-faction income against today's baseline; ADR 0033's top-share band; ROADMAP box | qa-engineer | P812, P814, P815, P796 | ~40 | CI report; lead |
| P823 | *Not triggered: Michael raised no jamb overlap at P798/P799.* *Conditional:* **jamb overlay**, the door frame drawn over the emerging tank, only if Michael finds the overlap wrong at P798/P799 | touch-ux-dev | P798, P799 | ~120 | sort and overlay tests; **Gate: Michael** |

Note (2026-12-01, P824, ADR 0061 §2 amended: one kind per field; the rows above stay as written):
- **P821 is withdrawn.** A field holds one kind, so there is nothing inside it to tell apart.
- **P822 is re-scoped** to the whole-field rule. It depends on P825 and P827 of
  `docs/plans/2026-12-01-separate-fields.md` (and on P796 as before), not on P812, P814 and P815.
  It measures per-seat income against the pre-P825 baseline on the fields nearer each seat. Its
  acceptance is in that plan.

All rows are under about 400 production lines. Split seams if a row grows: P792 into the door
timer and hold versus the birth and deferral skips; P793 into the INTENTS part and the INTEGRATE
twin (only together with its kernel); P812 into the scan and the yields.

## Order and lanes
The first visible win is the gate. P797 needs only P791, so the view lane starts as soon as the
format row lands, while the sim lane builds the drive-out behind `door_depth_milli` 0.

- **Lane S (sim, gameplay-dev):**
  - P791 → P793 and P794 in parallel (different kernels; each with its twin) → P792 → P796;
  - P795 in parallel any time after P810.
- **Lane V (view and art):**
  - P797 (after P791) → P798 and P799 in parallel → P809 → P808 (when P644a2 ships) → P823 only if
    asked.
  - The gates show only once P796 turns the drive-out on. Before that, P798/P799's gate is checked
    on a fixture scene with `door_depth_milli` set.
- **Lane D (dock):** P800 → P801 (after P797) → P802 → P805 (after P808); P803 after P818; P804
  after ADR 0059's P764 and P771; P807 after P802 and P803.
- **Lane L (lithium):**
  - P811 → P812, then P813, P814 and P815 in parallel;
  - the art rows P816, P818 and P819 from P810;
  - P817 after P811 and P816; P820 after P812; P822 last.
- **Interactions (verify the combined tree once before merging):**
  - P793 and P794 both touch `world_access.h` and the sanitizer; P794 merges second;
  - P796 and P812 both move trajectories (§Exceptions);
  - P800 and any `UnitLayer.gd` row;
  - P804 and ADR 0059's P764/P771 (`AirFx`).
- **Critical paths:**
  - drive-out: P810 → P791 → P793 → P792 → P796 (with P794, P795) → Michael sees P798/P799 on a
    live factory;
  - unload: P800 → P801 → P802;
  - lithium: P811 → P812 → P822.

## Landscape, portrait, zoom, reduced effects
- **Orientation:** world-space only, no UI. Nothing depends on the screen's shape. Help rows only.
- **Zoom:** the drive-out is about 40 px at zoom 1 and 80 px at zoom 2. Door frames soften at zoom 2
  like all buildings. The fields' chequer is 64 x 32 px a cell at zoom 1, 48 x 24 at 0.75.
  *Amended 2026-11-30:* a 2 x 2 square is 128 x 64 px at zoom 1, 96 x 48 at 0.75.
- **Reduced effects** removes the dock snap and turn and the pumping boost. Doors, arms and field
  art stay. The drive-out is the sim's, so it is the same with reduced effects.

## Budget
- **Sim:**
  - two row columns (8 bytes a row in the hash and the snapshot);
  - one compare per row in INTENTS, INTEGRATE and TARGETING;
  - the hold scan only while a done head waits;
  - no allocation.
- **Draw calls:** +0 (regions of the sorted page, no material, no modulate). ADR 0059's 20 / 21 / 27
  stand.
- **Atlas:**
  - +60 to +160 rows estimated on the cross page for all door and arm elements; every art row
    measures and pins its rows.
  - `main` has 816 rows left (`TODAY_CROSS` 2768), about 48 with PR #790's relief band (ADR 0059
    Context), so the art rows wait for P742 unless their measurement shows room.
- **View per frame:** doors one compare per door building; docks tanker rows times a few cached
  bay points; no allocation.

## Risks
- **A tank is yours 0.7-1.3 s later** (ADR 0060 §3's table), and it cannot shoot from the doorway.
  The AI shifts the same way. The balance harness re-baselines in Actions (P796).
- **Kernel twins.** P793 and P794 change two C++ kernels and their GDScript twins. The lockstep
  tests and the sanitizer harness (CI only) are the guard; a session never times them.
- **Every golden moves twice** (P791 layout, P796 trajectories), plus P812's: three re-pin rounds.
  Each lists its pins in the PR body.
- **Overlap at the door.** A unit standing on the apron is pushed aside while the new tank drives
  through it; for a few ticks they overlap. It is visible at zoom 2.
- **Hidden walls.** NORTH- and WEST-facing factories show no gate. Their units emerge from behind
  the building.
- **Born inside the wall.** The birth point may lie up to one step (up to 147 milli) deeper than
  the door plane. At most a few px of the tank's rear are inside the hall's wall in its first
  frame, under the open door.
- **The Ironward PNG path (P644a2) is not merged.** Ironward's shutter is SVG first; the baked
  frames follow in P808/P805.
- **The atlas is nearly full** with the relief band. The art rows are gated on measurement and P742.
- **Lithium:**
  - cross-match goldens with harvesting move (P812);
  - the AI's nightly numbers shift;
  - generated map codes of VERSION 6 stop working (none in players' hands; P698 has not shipped).
- **Readability of the chequer:** *amended 2026-11-30: the block chequer is that fallback, taken.
  The remaining risk is that a side's own squares are not read as its own; P821 stays conditional.*
  (Superseded: "If it reads as noise at zoom 0.75, P821's hint (answer 11) or a block pattern (a
  new ADR note) is the fallback.")
- **Pitfalls:**
  - every `data/**` merge starts `balance.yml`;
  - `IsoAtlas._collect_sheet` errors on an unknown `_f<K>` part, so the art rows depend on P797;
  - `GroundLayer.gd:266` reads the cap from the rules, not the snapshot (P817);
  - `how_to_play.tres:479` contradicts UF1 (P820).

## Still open
- **Watch item, kestrel's residual distance** (decided 2026-11-30: accepted for now by the lead,
  `|D| <= 4` per field, no map edit). Still open is only P822's income proof in Actions; if a
  cross-match income gap shows, a map edit (the one-tile shift, ADR 0061 Alternatives) becomes its
  own row. Decided the same day, not open: the generator's odd snap (yes, P815), the name
  `ore_square_cells` (confirmed), the 2 x 2 proof picture (Michael: yes) and the look at P817's
  gate (Michael, still to come).
  *Closed 2026-12-10 (P822, sheet row 59):* the income proof in Actions shows no seat income gap on
  any map (cross, top minus bottom per match: Kestrel +0.8 % ± 0.8, Heron -1.1 % ± 2.2, Curlew
  -0.6 % ± 1.3, on `main` 462838a6f), so no map edit. Numbers, runs and the faction income (for
  Michael, not tuned): `docs/balance/2026-12-10-p822-seat2-3.md`.
- **Name screen of Salt Hall and Brine Runner** (answer 7): done 2026-11-29 by web search, as
  ADR 0032 did. No game, unit or building of either name was found (nearest: "Salt Baths of
  Stormfall" in Wolcen, the AirMech unit "Runner", the RTS "Salt the Earth"), and neither is a
  Command & Conquer or Red Alert name. The fallbacks stay on file: Brine Works, Cell Works, Brinecar
  and Salt Runner.
- **The look gates** of every row marked **Gate: Michael**, the lithium art as screenshots
  (answer 12).
- **The lead's dated notes and ROADMAP row in P810.**
