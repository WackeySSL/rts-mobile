# Plan: generated rock becomes woods (row 256)

Status: **draft, 2026-12-17**, waiting for Michael's answers in section 9. Rows WOOD0 to WOOD4.
Base: `main` at f8b379d86. Decision record: `docs/adr/0071-generated-pockets-become-woods.md`
(proposed). Line numbers below were read on that base. "Measured" means a headless run on a
throwaway copy of the code in a scratch folder, not on the repo; nothing was timed.

## 1. Goal

Michael saw flat grey impassable rock on a generated High Ground map and said "mærkeligt gråt noget
... en skov havde givet mere mening". He was shown R0 (today), R3 (rocky ground) and R2 (dense
woods); his answer: "Tag R2 som skov". R2 counts as real woods: infantry walks through and vehicles
do not (look study: `shots/r254-rock-study/README.md` on `origin/claude/r254-high-ground-shots`).
The spot is kestrel_flats seed 12345, size 56, around (30, 38).

## 2. Where generated rock comes from today

| Source | Code | Measured share | Fate |
| --- | --- | --- | --- |
| Pocket fill, last resort (FOOT and TRACKED) | `MapPockets._put`, `game/sim/mapgen/MapPockets.gd:221-230`, called from `MapCheck._fill_pockets` (`MapCheck.gd:71-109`, classes `:15`) | most | woods (WOOD1) |
| Inside of a pocket whose rim only rises | `MapPockets.gd:198-214` | 186-246 cells on some maps | woods (WOOD1) |
| Houses and trees shut in by the rock | `_absorb`, `MapPockets.gd:300-329` | 4-8 cells | dropped: woods may hold a house (WOOD1) |
| Rock growth to the 37 patterns | `MapOutline._grow` / `_grow_block`, `MapOutline.gd:273-415` | 0 cells on all 30 maps | retired (WOOD3) |
| Rock-to-water repair | `MapOutline.repair_pockets` / `_flood`, `MapOutline.gd:165-264`; second fill `MapCheck.gd:42-53` | not split out | retired (WOOD3) |
| Features, fallback recipe | `MapFeatures` writes no rock (`MapFeatures.gd:14` is the only `ROCK`); `_flat` has no relief | 0 | none |

Measured on 30 maps (3 types; size 56 seeds 1-6, size 64 seeds 1-4):
- 20 of the 30 maps hold rock, up to 581 cells on one map.
- About 95 % of the rock fills FOOT pockets: low hollows that cliffs or water ring, which no ground
  unit reaches.
- Tracked-only rock (infantry reaches it, vehicles do not) is rare: 6 cells on the 18 maps of size
  56, plus one 255-cell pocket on kestrel_flats 64, seed 3.
- No rock stands on raised ground. Michael's spot is a FOOT pocket: a low hollow ringed by the
  plateau's cliffs.

**Cases.**
- **Tracked pocket that infantry reaches.** It becomes woods that infantry can enter. Foot reach is
  unchanged: the cells were reachable on foot and still are. This is the only new route infantry
  gets.
- **Pocket that no unit reaches on foot.** It becomes woods that nobody walks into. It looks like any
  other wood. A transport can set a squad down there (`Carry.gd:16` puts squads on free FOOT cells),
  which rock refused. A plateau inside that its cliffs cut off is already such a spot: it stays
  walkable (`MapPockets.gd:107-108`). The AI never unloads (no `UNLOAD` in `game/ai/`).
- **Ore, starts, crossings.**
  - A pocket that holds ore or a start still fails the map (`MapPockets.gd:101-106`).
  - Keep-clear cells (`MapOutline.keep_clear`, `:316-336`) only stop plateau, woods and water from
    covering them. The last resort ignores them today and still will; woods are no worse there,
    because the pocket is unreachable for vehicles anyway.
  - A crossing in a pocket still goes back to water (`:224-226`).
  - Ring 1: rock counts as raised and woods do not (`MapRelief.gd:576-582`), so fewer maps are
    refused.
- **HIGH and LOW.** The fill writes only LOW cells (`MapPockets.gd:99-100`, `:107-108`). The sim
  allows woods on HIGH, because `LOW_ONLY` lists rock, water, ore and bridge only (`MapRelief.gd:54`).
  The generator keeps woods low (`MapFeatures.clear`, `MapFeatures.gd:398-403`; `_bare` at
  `MapPockets.gd:233-237`), and the view draws props only on LOW cells (`WallLayer.gd:465-469`).
  So no new rule is needed for HIGH.
- **Cliffs and ramps.** Unchanged: cliffs are derived and cost 0 (`MapCheck.walk`, `:259-270`). The
  plateau option still comes first and keeps its ramp checks (`_raise`, `:336-365`).
- **The woods rule in the header** ("woods shut tracked units only", `MapPockets.gd:9`). Woods cost
  10/0/0 (`data/terrain/standard.tres:20-24`, foot/wheeled/tracked, `TerrainDef.gd:8-10`), so they
  shut wheeled units too. Wheeled always equals tracked
  (`tests/sim/mapgen/test_mapgen_rock_growth.gd:331`), so the two-class walk stays exact.

## 3. Design (ADR 0071)

1. **Last resort and rim inside write `MapFeatures.WOODS`** instead of `ROCK`. The `_absorb` calls
   go. The crossing-to-water rule stays.
2. **Settled woods:** in `MapPockets.fill`, a FOOT group whose LOW cells are all woods is skipped.
   This is a must-fix: without it, a FOOT pocket of woods counts as a pocket in every round of
   `_fill_pockets` (`MapCheck.gd:84-103`), and the generator spins until the budget runs out and
   refuses the map.
3. **The order of plateau, woods and water is unchanged.** I considered putting woods before water
   for tracked pockets and did not take it: it would change more maps for a rare case.
4. **`MapOutline` growth and the rock repair stay in WOOD1 as dead code.** They do nothing when
   there is no rock (`MapOutline.gd:183`). WOOD3 deletes them:
   - `repair_pockets`, `_flood`, `_grow`, `_grow_block`, `_bad_rock`, `_simple`, `_walks`;
   - `_ROUND`, `_SQUARE`, `_BLOCKS` if unused;
   - the second fill (`MapCheck.gd:42-53`);
   - `Result.grown`, `grown_woods` and `repairs` (`MapGen.gd:36-41`);
   - `MapOutlineDef.grow_sweeps`, `grow_cells_max` and `grow_woods_permille_max`, plus their lines
     in `data/mapgen/outline.tres`.

   It keeps `grow_clear`, which `keep_clear` reads (`MapOutline.gd:322`). It also keeps
   `count_misses` and the `rock_*` helpers: the kit counter mirrors them, and a hand map can still
   hold rock.
5. **No Command, no sim-state, no terrain-set change.** This is generator output only.

## 4. Map codes and pins

| Pin | Moves? |
| --- | --- |
| `MapGen.VERSION` (`MapGen.gd:10`) | 14 -> 15 (WOOD1), 15 -> 16 (WOOD3). `MapCode.VERSION_MAX` is 31 (`MapCode.gd:14`), so this is fine |
| `tests/sim/mapgen/test_mapgen_version.gd:16-17` | `PINNED_VERSION`/`PINNED_DIGEST` and the history comment, in both rows |
| `tests/sim/mapgen/test_mapgen_quality.gd` | `PINNED_DIGESTS` gets key 15 (WOOD1); key 16 = key 15 exactly (WOOD3 proof). `PINNED_FALLBACKS` ground 156 (`:24`) drops, because the rock defects go; re-measured |
| `test_mapgen_pockets.gd` | Cases that expect `ROCK` move: `:131`, `:140`, `:155`, `:181`, `:203`, `:324`, `:334` |
| `test_mapgen_pocket_rim.gd` | Cases that expect `ROCK` move: `:175`, `:224`, `:355` |
| `test_mapgen_rock_growth.gd` | Unchanged in WOOD1; deleted in WOOD3, except the wheeled = tracked case (`:331`), which moves to `test_mapgen_pockets.gd` |
| `test_mapgen_crossings.gd:14,182` | Re-checked, expected to hold |
| `tests/core/test_resume_generated.gd:130` | Comment only; version-relative tests (`test_map_code`, `test_generated_match`) do not move |
| `data/dev/perf_gate.tres` `golden_hex`, `bases_golden_hex`, `air_golden_hex` (`:85`, `:146`, `:183`) | **No**: hand maps `perf_arena`/`perf_bases` (`data/scenarios/perf_*.tres`), terrain set unchanged; the showcase has no golden (`tests/ui/test_perf_relief.gd:90`) |
| Smoke in `verify.sh` (`:104`, `--matches 3`) | **No**: fixed kestrel map by default (`scripts/run-sim-smoke.sh`, `--map`) |
| Missions | **No**: frozen `MapDef`s (`tools/missions/MapFreeze.gd:4-5`), none holds rock |
| Guide `GOLDEN_HASH` (`tests/ui/tutorial/test_guide_view_only.gd:125-127`) | **No**: tutorial map |
| `defs_hash` | **No**: no data def changes in WOOD1; in WOOD3 the outline preset is generator data (digest only) |

**Exception number.** The latest is 37 (ADR 0070, CRUSH3). As in P826, the generator digest and the
generated-map pins re-pin outside the exception scheme, so this row needs none. 38 stays free; a
fixed-map golden that moves is a bug.

## 5. Balance and the AI

- **Flow fields and costs are per class** (`KnownGround.costs_of`, `game/sim/KnownGround.gd:40`):
  FOOT pays 10 for woods, and wheeled and tracked pay 0 (blocked), never a high cost. So for
  harvesters (tracked, `data/units/harvester.tres`, `renew_tanker.tres`), dock lanes
  (`AiDockLane.gd:47-69`), the refinery walk (`AiEconomy.gd:537-553`), the search
  (`ReliefFacts` tracked ground, `AiSearch.gd:213`) and placement, woods are rock.
- **Squads.** `AiArmy` keys goals per class (`AiArmy.gd:446-453`), so infantry may cut through woods
  where tanks go round. That already happens with scattered woods. The new woods are mostly
  unreachable on foot, so large woods masses on the way are rare (the 255-cell case above). Whether
  this affects mixed waves is unverified until the run.
- **Building.** `scrub` is not buildable (`TerrainDef.gd:13` defaults to false), and `Placement`
  refuses it (`Placement.gd:88-94`). The AI places through the same check, so it may build next to
  woods but never on them.
- **Runs (GitHub Actions only, dispatched by the lead):**
  - `balance.yml` suite `generated` (`:43-45`), once on `main` before WOOD1 merges and once on
    WOOD1's head (artifact only), before merge.
  - Also `mapgen-quality.yml` and `ai-maps.yml` on WOOD1's head.
  - Many seeds draw new maps (fewer ring-1 refusals), so compare by type and size, not by seed.

## 6. Look

- **Recommendation: standard woods.** `PropKit` draws 1 to 3 trees per cell (`PropKit.gd:56-78`),
  with no view code and no data (lane s14 agrees). R2's three-times density and darkening would need
  new fields on `TerrainKitDef` or `ReliefLook` (30-60 lines, s14's estimate) and about 3x the
  sprites.
- **Sprite budget.** Woods per 64 map rise from 0-92 cells to up to about 600. That is about 1,200
  tree sprites with standard woods and about 3,600 with R2. ADR 0055 (line 275) pins relief sprites
  at 2,400 per 64 x 64 map. I found no test that enforces it, so WOOD2 counts them.
- **A `thicket` terrain id: rejected.**
  - It grows the terrain set, so every fixed-map golden moves (P681 precedent,
    `perf_gate.tres:53-54`, exception 27).
  - It needs new cases in `PropKit` (`:17`), `TerrainPalette`, `MapView` and the blend priority list
    (`TerrainKit.gd:114`).
  - If it costs 0/0/0, it contradicts "real woods"; if it costs 10/0/0, it equals woods.
  - "Deep woods" can instead be a view rule from the neighbourhood (WOOD4).
- **Gate:** Michael sees the spot drawn as plain woods before WOOD1 merges: zoom 1 and 2, lit and
  dim, portrait.
- **HOW_TO_PLAY** (`docs/HOW_TO_PLAY.md`, in WOOD1):
  - `terrain-basics` (`:128`): after "high ground stands up as a plateau ...", add "Ground that no
    army can reach is overgrown with woods." Keep "rock" in the list, because hand-made maps still
    have it.
  - `terrain-blocked` (`:129`): "Rock, water, cliffs and abandoned houses block all ground units"
    becomes "Rock (only on the training and some fixed maps), water, cliffs and abandoned houses
    block all ground units".
  - `terrain-woods` (`:132`): add "On a skirmish map, ground that vehicles cannot reach is woods:
    infantry walks in where a way leads in; a hollow that cliffs or water close off is woods only a
    transport's squads can reach."

## 7. Remaining rock (out of scope)

- `#` cells in hand map rows (`data/maps/*.tres`, counted with a script):
  - fixed skirmish maps: kestrel_flats 160, curlew_crags 396, heron_fords 46;
  - tutorials: tutorial_basics 20, tutorial_drills 6;
  - dev and perf: controls_test 166 (dev scenarios), perf_arena 114, perf_bases 34,
    walls_sandbox 5;
  - missions 0. No map rows in `scenes/dev`.
- The fixed skirmish maps play only when generated skirmishes are off
  (`GeneratedMatch.skirmish_enabled`, `game/core/GeneratedMatch.gd:23`), or when no seed within
  `SEED_TRIES` makes a map (`MapSelect.gd:29-30`, `:270-296`). Players do see the tutorials' rock.
- **Follow-up row:** the grey look of the rock on hand maps (R3 rocky ground, or woods in the map
  data). After WOOD1, the crest shadow over low rock that #1286 lacks can show only on `perf_bases`
  and `walls_sandbox`.

## 8. Rows (one PR each, production lines under ~400)

| Row | Lane | Depends | What | Size | Tests and gates |
| --- | --- | --- | --- | --- | --- |
| WOOD0 | architect | - | This plan + ADR 0071; dated notes in ADR 0055 go with WOOD1 | docs | 1 docs lens |
| WOOD1 | lead (sim) | WOOD0 accepted | §3.1-3.2, headers of `MapPockets`/`MapCheck`, VERSION 15, §4 pins, HOW_TO_PLAY rows, ADR 0055 dated notes | ~40-60 | See below; about 10 mutants; **gates: Michael's look (shot from WOOD2), balance before/after, mapgen-quality, ai-maps** |
| WOOD2 | s14 (view) | WOOD1 branch | The shot of the spot as plain woods; a headless count of relief sprites (trees + walls + relief) on the worst quality-suite map per size, against 2,400 | ~0 prod + test | 2 code lenses; feeds the gate |
| WOOD3 | lead (sim) | WOOD1 merged | §3.4 retire, VERSION 16, `PINNED_DIGESTS[16] == [15]` | ~250-300 deleted | Version and quality suites; about 5 mutants; no balance run (no map moves) |
| WOOD4 | s14 (view) | Michael picks "denser" | Optional deep-woods rule (cells whose 8 neighbours are all woods), data on the kit | ~30-60 | Sprite count from WOOD2 must still pass; Michael's look |

WOOD1 and WOOD2 run in parallel, and WOOD2 renders from WOOD1's branch. WOOD3 lands before the next
preview release, so map codes break once for players.

**WOOD1 tests (headless, gdUnit4, new suite `test_mapgen_pocket_woods.gd`):**
- No `ROCK` on any of the 90 digest maps, and every woods cell is LOW.
- A FOOT pocket of grass becomes woods and is settled. `MapCheck.run` ends within the budget, and a
  second run changes nothing (extend `test_mapgen_check_idempotent.gd`).
- On generated maps, the foot and tracked distances from both starts are the same before and after
  the fill on every cell that was reached.
- A crossing in a pocket is water, and a house in a filled pocket stays a house.
- The spot: kestrel_flats 12345 size 56 has no rock, and woods cover (30, 38) and its hollow.

**WOOD1 mutants:**
- the last resort back to rock;
- the rim inside back to rock;
- the guard removed;
- the guard also applied to TRACKED;
- "any woods" instead of "all woods";
- `_absorb` kept;
- woods written on a raised cell;
- a crossing turned to woods;
- woods before plateau;
- VERSION not bumped.

## 9. Questions for Michael

**Answered, Michael 2026-12-17: "Ja til alle 3"** (questions 2, 3 and 4, as recommended): closed
hollows become woods, a transport may set a squad down in one, and rock on the tutorials and fixed
maps is a later row, tutorials first. Question 1 waited on WOOD2's shot.

**Question 1 answered, Michael 2026-12-17, after the pr-1290 preview: "det ser fint ud"**: plain
woods, the same trees as every other wood. WOOD4 (denser woods) is dropped.

1. **Look:** plain woods, the same trees as every other wood, or R2's denser, darker woods inside
   big woods masses? *Recommended: plain woods. Decide after the shot; denser costs about 3x the
   sprites on the phone.*
2. **Closed hollows** (ringed by cliffs or water, no way in, as at your spot): woods too, or keep
   rock there? *Recommended: woods. That is what your spot is.*
3. **Transports:** may a transport set a squad down in such a wooded hollow? Rock refused it.
   *Recommended: yes. It is already possible on a cut-off plateau, and the computer never does it.*
4. **Rock on the tutorials and fixed maps:** a later row (R3 rocky ground or woods)? *Recommended:
   yes, after this lands, tutorials first.*
