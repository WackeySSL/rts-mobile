# Plan: pre-rendered terrain and buildings, SVG units restyled toward P655

Date: 2026-11-27. Author: architect. Row P654 is on branch `claude/p654-prerender-adr` (base
`main` at 7648d987).

Decisions:
- `docs/adr/0053-prerendered-terrain-and-buildings.md`, **accepted** 2026-11-27 in this PR (P654;
  P654b folded in). Michael chose "3D til terræn + bygninger, SVG-enheder" and "Vi kan starte der
  og så kan tanks laves til 3D senere når jeg har set det?" (the lead: yes), then answered the
  ADR's seven questions with "Godkend alle 7 (anbefalet)".
- CLAUDE.md's Legal, Layout and Stack lines are edited by the lead (#686, approved by Michael's answer 2), before any PNG art merges (P656 / P644).
- It builds on ADR 0050 (accepted, amended 2026-11-26): §8's one look, A1-A7's team panels, §1's
  byte budget and §6's zoom. ADR 0050 gets a dated note in this PR.
- The evidence is two prototype branches that are never merged: `claude/p653-prerender-prototype`
  (`docs/proto/p653/README.md`) and `claude/p655-detailed-tank` (`docs/proto/p655/README.md`).

This plan takes over these rows of `docs/plans/2026-11-24-treadline-restyle.md` once ADR 0053 is
accepted:
- P644 to P647 become the pre-rendered building batches here. They keep their numbers and are
  split into parts.
- P643 stays an SVG batch drawn under ADR 0050's amendment and waits only on P652. If P658 lands
  first, P643 follows P658's materials. If P643 lands first, P658 includes its four models.

The rows there are marked, not deleted. P648 and P649 (art proof and close-out) stay there, after
P647.

ROADMAP: one new checkbox in Phase 5, the terrain kit (row P656 and its parts).

## Goal
Michael, 2026-11-27: "3D til terræn + bygninger, SVG-enheder". So:
1. **A terrain kit pre-rendered from our own 3D models**, at the sprites' density: four variants
   of each terrain, blends, cliff edges at rock and shores at water. Roads are added in the map
   looks as decoration only (question 4, answered).
2. **Every building pre-rendered** from our own model data at today's density, with the team
   panels recoloured at match start. Ironward's 3x3 buildings come first, with the recolour pass
   (P644).
3. **The SVG units restyled toward P655**: darker gunmetal bodies, team colour on the turret and
   the skirt or side panels, a longer gun. One row for all 18 detail-2 models, Ironward first,
   Facet in its own white and graphite language (P658). Its band gate is already met (below).
4. **Michael's look check** (P659): 3D terrain and buildings in the game with the SVG units on
   top. There he decides whether units go 3D. No unit pre-render row is planned before that.

Scope guard. Not in this plan:
- Pre-rendered units (open until P659).
- 2x density.
- Roads that change movement (a sim and balance change).
- Fields, the wellhead, ore, effects, damage overlays, glyphs, icons and the UI: they stay SVG.
- New maps, map editing and animated water.
- Any change to the sim, a Command, a hash or `data/`.

These go to the lead's follow-up list.

## Affected modules
| Area | Files (main ones) | Rows |
|---|---|---|
| The bake tool | `tools/prerender/` (mesh builder, rig, bake scenes, Python post, `requirements.txt`, `owned.tres`), `scripts/prerender.sh` | P656a, P656b |
| The manifest | `assets/art/prerender/manifest.tres`, `tests/art/test_prerender_manifest.gd` | P656b, every art row |
| Model data | `assets/art/models/<faction>/<id>_detail.tres` (buildings), `assets/art/models/terrain/` (kit) | P656c, P656c2, P644b-P647b |
| Terrain kit | `assets/art/terrain/` (tiles, `kit.tres`, `looks/`) | P656c, P656c2, P656f |
| Ground view | `game/view/GroundLayer.gd`, `GroundAtlas.gd`, a new `TerrainKit.gd`; `game/ui/PerfBases.gd` (forecast: the edge layer, then the silhouettes) | P656d1, P656d3, P656f |
| Walls (ADR 0053 §7 amendment, option C) | new `game/view/WallKit.gd`, `WallLayer.gd`, `WallCover.gd`, `silhouette.gdshader`; `IsoAtlas.gd` (wall pieces and dim copies on `PAGE_SORTED`), `WorldSort.gd`, `FogLayer.gd` (patched cells to the walls), `GhostMemoryLayer.gd` (z 12), `UnitLayer.gd` (silhouette children), `AirLayer.gd` (lifted shadows), `IsoProjection.gd` (`px_to_tiles`), `game/input/PlayerController.gd` (ground taps), `TerrainKitDef.gd` (constants); `scenes/dev/walls_sandbox.tscn` | P656d2, P656d3, P656d5 |
| Recolour | `game/view/TeamRecolour.gd` (twin), `team_recolour.gdshader`, `TeamRecolourPass.gd`; a CI render step (`scripts/ci/run-render-tests.sh`, `.github/workflows/ci.yml`) | P644a |
| Atlas | `game/view/IsoAtlas.gd` (PNG frames, keyed parts), `WorldSort.gd` (owns the pass), `tools/artgen` (sheets of owned ids: `.png` paths, no SVG), the galleries | P644a2 |
| Same-scene check | `tools/artgen` composer (kit ground, twin-recoloured PNG buildings), `tools/artgen/same_scene_ground.tres` (new), `tests/art/test_same_scene.gd` | P656e |
| SVG units | `assets/art/models/**` (units), `assets/art/iso/**` (frames), `tools/artgen` `ArtPalette` (new body materials), STYLE.md | P658, P643 |
| Docs | ADR 0050 (notes), ADR 0023 (note), `assets/CREDITS.md`, `assets/art/STYLE.md`, `docs/HOW_TO_PLAY.md`, `docs/ROADMAP.md` | P654, P654b and the art rows |

Nothing in `game/sim`, `game/ai`, `game/core`, `native/` or `data/`. No row starts a balance run
(`data/**` is not touched).

## Command and data changes
- **Commands, `STATE_FORMAT`, the state hash, the defs hash:** none.
- **`data/`:** none. `kit.tres`, the look decor lists and `_detail.tres` are art under
  `assets/`, with no balance number in them.
- **Art formats:**
  - `IsoSheetDef` frames may be `.png`. `tools/artgen` writes those paths for owned ids.
  - A sheet lists its keyed parts, so `IsoAtlas` does not scan pixels.
  - New: the manifest resource, `TerrainKitDef` (`kit.tres`) and `SameSceneGroundBands`.
- **CLAUDE.md:** the Legal, Layout and Stack lines of ADR 0053 §6. CLAUDE.md's Legal, Layout and Stack lines are edited by the lead (#686, approved by Michael's answer 2), before any PNG art merges (P656 / P644).
  Until then no PNG frame or kit tile merges.

## Test plan (what is proven headless)
- **Manifest** (P656b, every art row after it):
  - every committed PNG matches its manifest line (sha256, bytes, size);
  - no PNG is missing from the manifest;
  - each frame is its sheet's canvas at its part's factor;
  - a source model whose hash moved without a re-bake fails, naming the id;
  - no owned id still has an SVG frame or card.
- **Bake tool** (P656a, P656b):
  - mesh builder face counts and normals;
  - the triangle cap of 60,000 refuses more;
  - the rig's constants equal `IsoProjection`'s and `ArtShadow`'s (read, never copied);
  - `prerender.sh`'s version preflight: exit codes for a match, a mismatch and a missing tool;
  - the post refuses a clipped sentinel pixel.
- **Recolour** (P644a), on committed fixtures cut from a P655-style render and its ground-truth
  re-render in Signal and Kobolt:
  - the twin's mean error is at most 3.5/255, p99 at most 40, at most 2 % of team pixels over
    12/255 and at most 2 magenta fringe pixels a frame (P653: 3.1, 38.9, 1.9 %, 1; P655: 2.5, 9,
    0.1 %, 0);
  - `coverage` is exact on crafted mixes;
  - CI only: the render test, shader against twin, at most 1/255 a channel.
- **Atlas** (P644a2):
  - a PNG sheet packs to the same regions and offsets as an SVG sheet with the same canvases;
  - keyed parts are per player and shadows per faction;
  - under the dummy renderer the keyed frames stay in the sentinel;
  - the page rows are within the 40-row tolerance.
- **Ground** (P656c, P656d1-P656d5, P656f):
  - Kit completeness: every terrain id has 4 variants, every mask of the choice table has a
    piece, each piece is 128 x 64 to 100 texels and its lip is at most 36 texels. From P656d4
    (ADR 0053 §7 amendment): every ground piece is exactly 128 x 64, the lips are gone, and each
    wall piece lies in the 128 x 136 canvas, at most 8 texels over its prism.
  - The walls (P656d2, P656d3, P656d5; the amendment's A11): the wall-piece choice tables; one
    row node per diagonal; the sort keys against ring-1 units on every shipped map; no material
    and only `PAGE_SORTED` regions on wall sprites; the three fog states and their write bound;
    the wall band at most 224 rows; no start or ore cell in a raised cell's ring 1 and the
    touched-cell counts pinned per map; `WallCover`'s three cells against a brute-force prism
    sweep; `ground_at`; the near-wall bytes; the silhouettes' rule, one material, z 11 and no node
    after warm-up; taps on silhouettes and walls, a box through a wall; the lifted aircraft
    shadows. Not headless: the shader's output (a CI render test once P644a's step exists).
  - The piece-choice tables, and the fixed cell hash in place of any random call.
  - The lip rule on every shipped map (from P656d1: no ground piece rises).
  - The writes: every cell once, then at most 9 per changed cell. There is no per-frame write.
  - `covers_map()`, and the SVG fallback for a terrain or look without kit pieces.
  - The ground page at most 512 rows of 4096 px.
- **Same scene** (P656e and every art row): the frozen bands of `same_scene.tres`, plus ADR 0053
  §8's ground bands:
  - the ground's mean saturation at most 0.30;
  - at most 5 % of the ground in a route triad's hue band;
  - no key-band pixel in the ground;
  - the ground's detail density at most 30 edges per 100 px²;
  - the 32 px greyscale spread at least 80 for every sprite over each kit terrain.
- **Per building batch** (P644b-P647b):
  - TEAM_SHARE by `coverage`, 30-65 % in the default view;
  - KRITISK at 20-50 % of the intact coverage;
  - the shape pairs under 0.85 in d06 and d10 (A4);
  - the 32 px greyscale spread at least 80;
  - the bytes per frame: 3x3 128 KB, 2x2 80 KB, 1x1 48 KB;
  - the page pins, and the manifest.
- **Per SVG unit row** (P658, P643):
  - the frozen same-scene audit green;
  - TEAM_SHARE 30-65 % (key band, A3) in the default view and 25-75 % in every direction;
  - the shape pairs under 0.85;
  - the 32 px greyscale spread at least 80;
  - the page pins.
- **Not headless:**
  - the look (Michael, P659);
  - the softness at zoom 2.0;
  - the readback and bake time on the phone (CI's `atlas_bake_ms`, the phone card in P659).

## Rows
Line counts are production lines changed (tests, fixtures, art, model data and docs do not count;
CLAUDE.md). Code in `tools/` counts, as in the restyle plan.

| Row | Owner | Depends | What | Acceptance (tests) | HOW_TO_PLAY | Prod. lines |
|---|---|---|---|---|---|---|
| P653 | art-director (another lane) | none | **Done as a prototype** (`claude/p653-prerender-prototype`, 5d2fa55d, never merged): tank, 3x3 building and terrain patch pre-rendered; `recolour2`; numbers | its own | none | n/a |
| P655 | art-director (another lane) | P653 | **Done as a probe** (`claude/p655-detailed-tank`, 9c6dcd71, never merged): a detailed Ironward `heavy_tank` (42,032 triangles) at 1x; the verdict "close at zoom 2, not at zoom 1"; recolour mean 2.5/255 | its own | none | n/a |
| P654 | architect | P621c merged | **This PR.** ADR 0053 (accepted 2026-11-27, P654b folded in), this plan, the ADR 0050 notes, the restyle plan's row notes, the ROADMAP row | docs lens | none | 0 |
| P654b | architect + lead | Michael's answers | **Done inside P654** (2026-11-27, "Godkend alle 7 (anbefalet)"): ADR 0053 accepted with the answer under each question; status notes in ADR 0023 §5 and ADR 0050; rows adjusted (P656f kept: roads as decoration). CLAUDE.md's Legal, Layout and Stack lines are edited by the lead (#686, approved by Michael's answer 2), before any PNG art merges (P656 / P644). | docs lens | none | 0 |
| P656a | art-director | P654 merged | **The bake tool's core** in `tools/prerender/`, rewritten from P653 and P655 (not copied): the mesh builder (ArtMesh faces with bevel strips, plane-clipped solids, cylinders, domes, tori), the `_detail.tres` reader, the rig (an orthographic camera at `IsoProjection`'s angles, the sun along `ArtShadow`'s direction, fill, sky, SSAO), the hull and turret rig and 16 directions (unit-ready, ADR 0053 §1), the 60,000-triangle cap. `scripts/prerender.sh` with the pinned-version preflight (stops and names the difference; installs nothing) | mesh face counts and normals; the cap; the rig constants read from `IsoProjection` and `ArtShadow`; the preflight's exit codes | none | ~380 |
| P656b | art-director | P656a | **The post and the manifest.** The Python post (linear-light box filter to 1x, exposure gain only, PNG with no time, gamma or ICC chunks), `requirements.txt` pins, the refusal of clipped sentinel pixels; `assets/art/prerender/manifest.tres` and its writer; `prerender.sh --check` (re-render and compare only on the pinned stamp); `tests/art/test_prerender_manifest.gd` | the manifest test on a committed fixture PNG; a moved model hash fails; `--check` refuses another stamp | none | ~260 |
| P656c | art-director | P656b; the lead's CLAUDE.md edit (#686) | **The terrain kit, standard look**: the terrain model data under `assets/art/models/terrain/`; about 80 pieces (6 terrain ids x 4 variants, 8 blends, about 12 cliff lips, about 12 shores, water variants; the road pieces are made here and placed in P656f); `assets/art/terrain/kit.tres`; the manifest lines; the CREDITS row; STYLE.md "Terrain kit (ADR 0053)" | kit completeness; sizes; the lip at most 36 texels; no key-band pixel; the kit PNGs at most 5 MB; the manifest | none | art |
| P656c2 | art-director | P656c | **The two map looks' variants** (Curlew Crags, Heron Fords) as kit pieces, at most 4 per terrain they replace. A look kit is the standard kit plus re-baked pieces for the look's terrains: bases, their blends and shores, the grass and sand roads; for crags also the rock walls (P656d4); relief crests and props stay standard (lead, 2026-11-29). Split: **P656c2a heron** (grass, sand, water; brings back `terrain-roads`), then **P656c2b crags** (grass, sand, scrub, rock) | the same as P656c, per look; the ground page with each look at most 512 rows, the wall band within its cap (measured) | none | art; Michael (colour sheet next to the SVG look, real-game road shots at zoom 1 and 0.75) |
| P656e | art-director | P656c | **The same-scene sheet on the kit ground.** The composer draws the kit's tiles in place of the SVG diamonds, and PNG buildings through the twin once P644a has merged (until then the SVG ones); `tools/artgen/same_scene_ground.tres` (new) with ADR 0053 §8's ground bands, set from today's diamonds and the kit; `same_scene.tres` untouched. The PR attaches the sheet at four zooms | the frozen audit green; the ground bands green; a crafted over-saturated ground tile fails | none | ~150 |
| P656d | gameplay-dev | P656c | **Split (2026-11-28, Michael's option C, ADR 0053 §7 amendment) into P656d1-P656d5 below; this row is kept as the brief and is not built as one PR.** **The ground wiring** (ADR 0053 §7): `TerrainKit.gd` (the pure piece choice, a fixed cell hash for the variants), `GroundAtlas` on the kit page, `GroundLayer`'s base and edge layers at scale 0.5, rewrites of the changed cells and their 8 neighbours, the lip rule, the SVG fallback. P656c look notes (lead and Michael's look gate, 2026-11-27): (1) **raised plateau**: draw rock cells with a y-offset equal to the lip height, so the plateau sits up and the lip is its face, as in P653 (today every rock cell sits at ground level and the lip only rises into the cell behind, so cliffs read low and thin); RISE_MAX (36) caps the wall; (2) the **inner-corner stub**: a small pillar where an inner and an outer corner lip meet, pick or order pieces so it does not show; (3) the **lip rule** from each piece's PNG height minus 64 (a back-edge lip rises into the cell behind); (4) the boulder variant (`base_2` grass, `base_3` rock) on one cell in eight by the hash; (5) masks with no piece (three open edges, two opposite ones) take the nearest piece; (6) the coastline still steps on the diamond grid, so pick shore pieces with a lookahead or accept it. **The P653 wall** (Michael, 2026-11-28: "jeg undrer mig hvorfor du ikke kan lave terræn væggen som du allerede har lavet i prototypen?"): P656d delivers it: (7) raise the rock cells (note 1); (8) raise RISE_MAX so a lip can be as tall as P653's wall, about 64-80 px (an amendment to ADR 0053 §7's 36-texel lip and the kit tests' 64-100 texel height, in this row); (9) bake the lip faces with P653's own cliff method (the strata and edge of `docs/proto/p653/tools/build4.py` / `tools/prerender/bake_terrain.gd` on `claude/p653-prerender-prototype`), not a new one; the taller lips' kit re-bake rides with P656d. `PerfBases`' forecast constants and their test move only if the edge layer adds a call | the choice tables; the lip rule on every shipped map; the write bounds; `covers_map()` and the fallback; the page budget; `test_ground_*` and `test_perf_bases.gd` | `terrain-basics` (blends, cliffs at rock, shores at water, four arrangements) | ~300 |
| P656d1 | gameplay-dev | P656c | **The ground wiring, flat** (ADR 0053 §7, amendment A2): `TerrainKit.gd`, the pure piece choice (base variant by a fixed integer cell hash, the boulder on 1 cell in 8; the edge piece by mask and priority ore > scrub > sand > grass; shores on the water cell; a mask with no piece, three open edges or two opposite ones, takes the nearest piece; no `randi`/`randf`, no Node); `GroundAtlas` on the kit page; `GroundLayer`'s base and edge layers at scale 0.5; a change rewrites the changed cell and its 8 neighbours, nothing per frame; `covers_map()`; the SVG fallback. **Rock is its flat base piece**: no rock lip is drawn (A2; the walls come in P656d2-P656d4). Shores and blends rise 0. The coastline keeps the diamond step (a lookahead is a follow-up). `PerfBases` `CALLS_FORECAST`, `CALLS_STRIKE`, `CALLS_WORST` 17, 18, 23 → **18, 19, 24** (the edge layer) with the card line's test. P656d's notes 4-6 land here | the choice tables, every priority pair and the no-piece fallbacks; the hash (fixed values on crafted cells, 1 in 8 boulders on a 64 x 64 grid); **every piece the ground layers draw on every shipped map is its 128 x 64 diamond**; the writes (every cell once, then at most 9 per changed cell); `covers_map()` and the fallback; the ground page at most 512 rows per look; `test_ground_*`; `test_perf_bases.gd`. **Look gate** (Michael, phone preview): the flat kit ground on a cross and a mirror map, portrait and landscape, zoom 0.75-2.0, next to P653's scene | `terrain-basics` (blends, shores at water, four arrangements; rock flat until P656d3) | ~300 |
| P656d2 | gameplay-dev | P656c (beside P656d1 and P656d4) | **Raised walls in the sorted world, behind a flag** (amendment A1, A3-A6, A9's `GhostMemoryLayer`): `WallKit.gd` (pure: each raised cell's face, top and rim by its front and back masks and the cell hash); `WallLayer.gd` (the raised set, every rock cell when the look has wall pieces; one row node per diagonal under `WorldSort` at y = (d + 1) x 16, its pieces face, top, rim at their cells' centres; the three fog states from the cells `FogLayer` patches; a rebuild on `match_serial` and `map_version`); `IsoAtlas` packs the look's wall pieces and their dim copies once, after every sheet (PNG through the imported texture's image), `WorldSort` bakes them with the map's look (the look joins the atlas key); `TerrainKitDef` constants `RISE_MAX` 64, the 128 x 136 canvas, its origin (64, 104), `RIM_MAX` 8 (whichever of P656d2 and P656d4 merges first adds them, as the ADR names them); `GhostMemoryLayer` z 5 → 12. `WallLayer.walls_enabled` is **off** in `scenes/main.tscn` and the perf scenes and on in a new `scenes/dev/walls_sandbox.tscn`, so `main` never shows hidden units without silhouettes. Tests use fixture pieces under `tests/fixtures/walls/` | the choice tables (every front and back mask); one row node per diagonal at its y; on every shipped map the sort keys put each raised cell after a unit in its ring 1 behind and before one in front; every wall sprite shows a `PAGE_SORTED` region and has no material; the three fog states and the write bound (k patched wall cells, at most 3 k writes); the page pins, the wall band at most 224 rows; no start cell and no ore cell in a raised cell's ring 1, and the touched-cell counts (kestrel 119, curlew 281, heron 60, basics 13, drills 6) pinned; the fallback (no wall pieces: no wall); `GhostMemoryLayer`'s z; `test_perf_bases.gd` unchanged (walls off). **Look check** (lead): the sandbox with units in front of and behind a wall, both orientations | none (flag off) | ~360. **Split** if over ~400: the fog states (A6) become P656d2b, and the flag stays off until it merges |
| P656d3 | gameplay-dev | P656d2, P656d4 (P656d1 for the constants) | **Silhouettes and picking; the walls go on** (amendment A7, A8): `silhouette.gdshader` (the x-ray: team texels keep their hue, the rest one dark body colour; drawn only where one of the three cells is raised and in front of the unit, from a one-byte-per-cell mask texture and `MODEL_MATRIX`'s origin; 32 and 16 as uniforms from `IsoProjection`); `WallLayer`'s near-wall bytes and mask texture; two silhouette children per rig in `UnitLayer` (made and pooled with the rig, region written with the part's, z 11, the one material `WorldSort` owns); `WallCover.gd` (the twin: the three cells, `front_cell`, `ground_at`; `IsoProjection.px_to_tiles`, the unrounded ground point); `PlayerController`'s ground taps (move, the strike's aim, the carrier's unload point) through `ground_at`; placement unchanged; `PerfBases` `CALLS_WORST` 24 → **25** and the card line's silhouette clause; `walls_enabled` **on** in `scenes/main.tscn` and the perf scenes. First commit: the shader in the sandbox on desktop and the web preview; if `MODEL_MATRIX` is not each sprite's own under batching, the row stops and brings it to the architect | the twin's three-cell set equals a brute-force prism sweep (crafted grids, 4 samples a px); `ground_at` on tops, faces and flat ground; the near-wall bytes; a silhouette shows exactly for a shown rig in a near-wall cell (own; an enemy only in vision; never for a building); no node made after warm-up over 300 frames; all silhouettes share one material at z 11; a tap at a hidden unit's centre selects it; a box over a wall selects the hidden own unit; a tap on a wall top gives a Command target in the wall's cell; `RISE_MAX` = 2 x 2 x `HALF_H` texels; `test_perf_bases.gd`. The CI render test (shader against twin) only if P644a's xvfb step exists. **Look gate** (Michael, the brief's): a cross and a mirror map, portrait and landscape, zoom 0.75-2.0, next to P653's scene, units in front of and behind walls, both players' silhouettes, the fog states. No merge before Michael says yes | `terrain-basics`: rock walls stand up and hide what is behind them; a unit behind a wall shows as a dark shape with its team colour, and a tap on it selects it (`.md` and `.tres`) | ~300 |
| P656d4 | art-director | P656c and this amendment (beside P656d1 and P656d2) | **The wall re-bake at 64 texels** (amendment A3): `rock/wall_face/se`, `sw`, `s`, `rock/wall_rim/ne`, `nw`, `n`, `inner_n` and `rock/wall_top/0-3` (the rock base variants) for the standard look, and for P656c2's two looks if they have merged (else P656c2 makes them), with P653's own cliff method (the strata and the ragged edge of `build4.py` / `bake_terrain.gd` on `claude/p653-prerender-prototype`) through `tools/prerender`; each a crop of the 128 x 136 canvas, origin (64, 104), at most 8 texels over the prism; the inner-corner stub does not show; the 12 `rock/lip/*` pieces and their manifest lines removed; `kit.tres`; the kit test (ground pieces 128 x 64, wall pieces inside the prism plus 8, the rise 64, replacing "lip at most 36" and "64 to 100 texels"); the CREDITS rows; STYLE.md "Terrain kit" gets a wall part; the same-scene sheet with a wall line and units in front of and behind it, composited in A4's order | kit completeness per look; sizes; no key-band pixel; the light order on the faces; the kit PNGs at most 5 MB; the manifest. **Look gate** (Michael): the sheet next to P653's | none | ~150 (tools) + art |
| P656d5 | gameplay-dev | P656d2 (beside P656d3) | **Aircraft shadows on wall tops** (amendment A9): `AirLayer` draws a shadow whose ground point lies in a raised cell 32 px up at z 19, every other one at z 2 as today | crafted aircraft over flat ground, over a raised cell and across a wall's edge: the shadow's point and z; no node made per frame. **Look check** (lead): `tutorial_air` with the walls on | none | ~60 |
| P656f | gameplay-dev | P656d1 (question 4 answered: decoration) | **Roads as decoration** in the map looks (`assets/art/terrain/looks/<look>/decor.tres`, cells and road pieces; a road replaces the base piece). No sim or movement change | the decor list loads; road cells only on passable ground; the write bound unchanged; no `data/` file touched | **New row** `terrain-roads`: roads are only looks, units are not faster on them | ~120 |
| P656f2 | lane s5 | P656f | **Roads wider to scale** (Michael, 2026-11-29: the road was far too narrow beside tanks and infantry; he chose a single-cell road of 0.70 tile, not two-cell roads): the road models' asphalt 0.36 to 0.70 tile and shoulder 0.46 to 0.84, the standard kit and the looks' roads re-baked; no code, no sim change | the road pieces' sizes and the manifest | none | art |
| P656g | lane s5 (gameplay-dev + art) | P656c, P656f | **Edge pieces by neighbour** (Michael, 2026-11-29: soft rock corners, uneven sides; a shore in the colour of the land it meets): `TerrainKit.edge_key` takes `<own>/<kind>/<neighbour>_<mask>` before the plain mask; shores per neighbour (grass, sand, scrub) and a new `rock/edge` kind with the shore masks, ragged and rounded, at most 35 % of the rock cell (lead: at least ~65 % stays rock); the standard kit's 72 pieces. P656h (a hashed choice among edge variants) stays open | key choice and fallback, rock coverage, shore tone, the ground page at most 512 rows (408 pinned) | none | ~45 code + art |
| P656c2s | lane s5 | P656c2a, P656g | **Standard rock and scrub read as blocked** (Michael, 2026-11-29, for Heron; the lead, 2026-11-30, for every kit map): the standard kit's rock bases 0-2 get 3 to 5 low boulders inside the rock edge (bases 3-8 keep their stones) and its scrub bases 5 to 7 low shrubs over their tufts, Heron's generator in the standard tones; and **the faint seam line** along a blend's full side (the see-through, darker sides of its discs past the diamond, also in the shores) is gone: `post.py --ground` gives a ground piece's see-through rim the colour just inside its edge (a bridge's pieces excepted); every ground piece of the standard and Heron kits re-baked | every rock and scrub base carries raised detail; no ground piece of either kit has a rim darker than its edge; the post's rim rule; the pages' rows unchanged (408 each, measured) | none | ~40 code + art; Michael (Kestrel Flats before and after) |
| P656h | lane s5 | P656g | **Edge variants by hash** (s3's scope notes): N variants of each side piece (shores, rock edges, then the blends, the scrub edge included), chosen by an edge-and-vertex hash so that the pieces of two cells sharing an edge agree and a long straight edge does not repeat; a before/after sheet from real captures | the hash is the same from both cells of an edge; the ground page with the variants at most 512 rows (pinned) | none | ~60 code + art |
| P658 | art-director | P652 merged | **The SVG unit restyle toward P655, one row:** all 18 detail-2 models of P638-P642, Ironward first, then Facet in its own white and graphite language; P643's four models too if P643 has merged first. **The band gate is met** (throwaway measure on `main` c09c91be, nothing committed): (1) Ironward `heavy_tank` with the P652 `faction` → `team` swap and gunmetal step s3, as **new** materials (not the shared iron and steel): iron #2B2E32, steel #5C6066, body #4A4D52, reads `tone_sat` 0.132, `tone_sat_all` 0.379, 32 px spread 142.5, max mirror overlap 0.78, TEAM_SHARE 43.2 %, every frozen same-scene band passes; (2) Facet `renew_tank` at t2: graphite #2B2E32, titanium #5C6066, white kept, reads `tone_sat` 0.113, `tone_sat_all` 0.325, spread 199.5, TEAM_SHARE 52.1 %, all pass. **Binding bands, so the design limits:** `black_edge_max` 0.02 binds first (iron #212427 gives 0.223); `light_left_min` -0.04 binds second, Ironward only (s3b #25282B gives -0.042). The darkest body tone stays at about #25282B or lighter, and a right side is never much darker than its left. **The gun:** +0.2 tile longer (mirror overlap 0.78 → 0.685, spread -3); a taller turret gives nothing and is not taken. The team colour sits on the turret and the skirt or side panels (TEAM_SHARE 30-65 %, A3). **Stop rule:** if a longer barrel would move projectile spawns (muzzle points in `game/view` or `data/`), that change is a separate row and this one keeps today's muzzle points. STYLE.md "Unit restyle (P658)". **Split** into P658a (Ironward) and P658b (Facet) only if the production diff (the `ArtPalette` materials and any generator code; model data and frames do not count) goes over about 400 lines | per-unit checks for all its models; the frozen audit green with `same_scene.tres` byte-identical; `--check` clean; the page pins | `units-look`, `units-look-aircraft`, `units-look-carrier`, `units-look-minelayer`, `units-medic-squad-look` if their words change | art (+ materials) |
| P643 | art-director | P652 | (The restyle plan's row.) **Facet support and air**, still an SVG batch drawn under ADR 0050's amendment. If P658 has merged, it uses P658's materials; if not, P658 later takes these four models too | per-unit checks | the look rows of its models | art |
| P643b | art-director | P658 (#698), P643 | **Facet support and air onto gunmetal**: renew_linecar/seeder/fighter/bomber graphite->gunmetal, titanium->gunsteel (P658's renew materials); white, glass, mint and team panels unchanged; no palette or geometry change; HOW_TO_PLAY units-look/-aircraft/-carrier/-minelayer copy from "graphite, titanium" to P658's "dark gunmetal" wording (.md + .tres); STYLE rows + changelog | TEAM_SHARE 30-65/25-75; same-scene `problems` empty and same-scene.sh 0 (watch light_left_min, the Swift sits at -0.036 since P658); shape pairs < 0.85; matrix max not above main's; page pins re-pinned | units-look* copy | ~0 |
| P644a | gameplay-dev | P654 merged | **The recolour** (ADR 0053 §4): `TeamRecolour.gd` (the twin, `recolour` and `coverage`), `team_recolour.gdshader`, `TeamRecolourPass.gd` (the SubViewport pass, the readback, sync if `force_draw` works on desktop, Android and web, otherwise awaited behind the loading card; never a frame with sentinel magenta). The CI render step under `xvfb-run` with Compatibility. Fixtures: crops of a pre-rendered frame and its ground truth | the twin's error bounds; `coverage`; the render test in CI (at most 1/255); a runner without xvfb stops the row | none | ~250 |
| P644a2 | gameplay-dev | P644a, P656b | **The PNG path in the atlas**: `IsoAtlas` reads `.png` frames (`keep` importer, `load_png_from_buffer`), takes the keyed parts from the sheet, recolours per player through `WorldSort`'s pass, and resizes with Lanczos only below scale 1.0; `tools/artgen` writes `.png` paths and no SVG for the ids in `tools/prerender/owned.tres`; the galleries show PNG sheets. A fixture PNG building under `tests/art/fixtures` | regions and offsets equal to an SVG sheet of the same canvases; per-player keyed slots; the sentinel under the dummy renderer; `gen-art.sh --check` clean; the gallery tests | none | ~220 |
| P644b | art-director | P644a2, P656e, P658 | **Ironward 3x3, part 1**: `headquarters`, `refinery`, `vehicle_factory`. Detail data, bake (`hull`, `dmg2` with `char` and `hide`, `shadow`, cards in the faction colour), the manifest, CREDITS, SVG frames and cards deleted, `owned.tres`, the page pins. The PR attaches the same-scene sheet beside the SVG units on the kit ground | per-building checks; TEAM_SHARE by coverage at most the model's SVG key-band share + 2 points and at least 2 % (detail-1 buildings; Michael, 2026-11-29, option A: the team area the ArtModel has, no large team panels; was 30-65 %, ADR 0050 A3's band for detail 2 and up; `test_artgen_readability.gd`'s 2-12 % is on its exact-tone measure, ADR 0053's P644b note); KRITISK 20-50 %; at most 128 KB a frame; the frozen audit and the ground bands green | `buildings-look` if its words change | art |
| P644c | art-director | P644b | **Ironward 3x3, part 2**: `fossil_airfield`, `fossil_space` (16 anim frames), `fossil_strike` (4 anim frames), anim crops at most a quarter of the body | as P644b | as P644b | art |
| P644d | art-director | P644a2, P644c | **The Ironward 3x3 buildings in the game** (split out of P644b by the lead): `owned.tres` gets the six ids, their sheets go `png`, their frames are published with the manifest, their SVG frames and cards are deleted; the PNG cards (`BakeCard.gd`, `prerender.sh --card`: the SVG card's plate with the building's bake on it, the key in the faction colour); the UI reads cards through `CommandBar.card_art`; `SameScene` reads PNG frames; the CREDITS rows. In-game shots at zoom 1 and 2 to Michael before the push | every frame and card of an owned id a listed PNG; no SVG left for an owned id; each card the bake of its frames; the plate kept around the picture; no key left on a card; the frozen audit and the ground bands green | none (`buildings-look` unchanged: the roles, names and damage words hold) | ~210 |
| P659 | architect + lead | P644c, P656d3, P658 | **Done 2026-12-03** (ADR 0053, "The look check"): (1) buildings kept, P645 starts; (2) no 3D units now, P658's look stays, 3D tanks perhaps after all buildings are seen. **Michael's look check of 3D terrain and buildings with SVG units; he decides on 3D units.** He plays a cross and a mirror match on the phone (both orientations, zoom 0.75 to 2.0), with the perf card's draw calls and `atlas_bake_ms`. Recorded: (1) keep pre-rendered buildings (yes: P645 starts; no: P645-P647 return to the restyle plan's SVG batches and P644's ids leave `owned.tres` in one row); (2) 3D units yes or no (yes: a unit ADR and plan with P655 as the start, `heavy_tank` first; no: P658's look is the units' look) | Michael's answers in ADR 0053 | none | 0 |
| P645a | art-director | P659 (buildings kept) | **Facet 3x3, part 1**: `renew_hq` first, in ADR 0050 §2's faceted form, then `renew_refinery` and `renew_factory`. Each pair with its P644 counterpart under 0.85 in d06 and d10. **`renew_hq`, `renew_refinery` and `renew_factory` done 2026-12-03** (ADR 0053's P645a note) | as P644b; the pairs | none | art |
| P645b | art-director | P645a | **Facet 3x3, part 2**: `renew_airfield`, `renew_space`, `renew_strike`. **Michael, 2026-12-07: grounded, down-to-earth buildings that show what they do** (look only; gameplay and names unchanged): `renew_space` (Zenith) becomes a control centre, a research and office complex with an antenna mast and a large satellite dish (no launch tower, rocket or spacecraft look); `renew_strike` (Dusk Array) a hardened launch site (silo or angled rail) with the missile standing ready, its `launch` emitter at the missile's tip. Ironward's Skyrig and Deep Bore follow the same rule when they are next built (no work now). **`renew_airfield`, `renew_space` and `renew_strike` done 2026-12-07** (ADR 0053's P645b note) | as P645a | none | art |
| P646a | art-director | P645b | **Ironward 2x2**: `barracks`, `power_plant`, `fossil_engineering`, `fossil_radar` (16 anim frames), `fossil_weld_shed`. **Done 2026-12-08** (ADR 0053's P646a note) | as P644b, 80 KB a frame | none | art |
| P646b | art-director | P646a | **Ironward 1x1 with heads**: `defence_turret`, `fossil_aa` (16 head directions, trimmed boxes, unit-style rig). **Done 2026-12-08** (ADR 0053's P646b note: the bake's head support, the head boxes from alpha, the head on the card) | as P644b, 48 KB a frame; head pins within 40 rows; acceptance (P645b, 2026-12-07): PNG head sheets ship tight `boxes` from alpha (no whole-canvas heads), and the end-state kit rooms stay at least 532 | none | art |
| P647a | art-director | P646b | **Facet 2x2**: `renew_barracks`, `renew_power`, `renew_engineering`, `renew_radar`, `renew_drone_dock`; the pairs with P646a. **Done 2026-12-08** (ADR 0053's P647a note) | as P646a; the pairs | none | art |
| P647b | art-director | P647a | **Facet 1x1 with heads**: `renew_defence`, `renew_aa`; the pairs with P646b; KRITISK restored to 20-50 % for every building (the restyle plan's P647 item). **Done 2026-12-09** (ADR 0053's P647b note); both towers' KRITISK is 33-44 % with the head counted; the 20-50 % rule for all 26 buildings landed with row 114c (2026-12-09, ADR 0053's row 114c note) | as P646b; KRITISK 20-50 % for all 26; acceptance (P645b, 2026-12-07): PNG head sheets ship tight `boxes` from alpha (no whole-canvas heads), and the end-state kit rooms stay at least 532 | none | art |

After P647b come the restyle plan's P648 (art proof) and P649 (art phone check, close-out).

### Order, lanes and the critical path
- **The lead's order:** P621c (done) → P652 ∥ P654 → P656 and P658 → P644 → P659.
- **Can start once P654 has merged**, each in its own lane:
  - Lane P (art-director): P656a → P656b → P656c → P656c2 and P656e.
  - Lane R (gameplay-dev): P644a, then P644a2 (after P656b).
  - Lane W (gameplay-dev): P656d1 after P656c, then P656f.
  - Lane W2 (gameplay-dev): P656d2 after P656c (beside P656d1), then P656d3 once P656d2 and
    P656d4 have merged. P656d5 after P656d2, in any free gameplay lane, beside P656d3.
  - Lane P also takes P656d4 (art-director) after P656c, beside P656c2 and P656e; it merges
    before P656d3.
- **Lane G (art-director, the page pins, one PR at a time):** P652 (open), then P658 and P643 in
  whichever order they are ready (both wait only on P652). P658 does not wait for P654; its band
  gate is met.
- **Buildings:** P644b (after P644a2, P656e, P658) → P644c → P659 → P645a → P645b → P646a →
  P646b → P647a → P647b → P648 → P649. Corrected at P645b (2026-12-07): PNG frames are keyed per
  player (`IsoSheetDef.keyed()`), so a building's unkeyed SVG `anim` and `door` frames gain one
  copy in their own faction's mirror class when it moves to PNG; the cross and mission pages shift
  only by tie-break. Heads move the rows more (P646b, P647b). The building rows still go in series, because each one
  edits the manifest and the page pins.
- **Shared files:**
  - The walls (2026-11-28): `TerrainKitDef.gd` (P656d2 and P656d4: the first adds the
    constants), `IsoAtlas.gd` (P656d2 and P644a2), `PerfBases.gd` and its test (P656d1, then
    P656d3), `scenes/main.tscn` (P656d1, P656d2, P656d3), `FogLayer.gd` (P656d2), `UnitLayer.gd`
    (P656d3). Verify the combined tree before the second of a pair merges.
  - `assets/art/prerender/manifest.tres` and `tools/artgen/owned.tres`: one open PR at a time.
    The second to merge merges `main` first.
  - `tests/view/test_iso_atlas_budget.gd`'s pins: lanes G and the building rows. Verify the
    combined tree before the second merge.
  - `assets/CREDITS.md`, STYLE.md and `HOW_TO_PLAY.md`. Row P657 (the Ironward rename) works in
    the same files: the second to merge merges `main` and keeps both.
- **Critical path:** P654 → P656a → P656b → P656c → P656e → P644b → P644c → P659. The walls'
  chain, P656c → P656d4 ∥ P656d2 → P656d3, ends before P659 needs it if the art re-bake keeps pace. P644a and
  P644a2 run beside it. The longest chain to the end is the building series after P659.

### Owners of HOW_TO_PLAY rows
- `terrain-basics`: P656d1 (flat kit ground), then P656d3 (walls and silhouettes).
- `terrain-roads` (new): P656f.
- `units-look`, `units-look-aircraft`, `units-look-carrier`, `units-look-minelayer` and
  `units-medic-squad-look`: P658 and P643, for their own models.
- `buildings-look`: P644b, then each building row if its words change.

## Risks
1. **The look gain on buildings is smaller than hoped.** P653 used blockouts, and P655 showed that
   fine detail is lost at 1x. The gain is light, edges and occlusion, not rivets. Lever: P659,
   where Michael can stop the buildings after P644 (P645 waits for him).
2. **Two art sources on one map.** The same-scene check, with ADR 0053 §8's ground bands, guards
   it. Michael's eye on every sheet is the final check.
3. **The readback at match start.** `force_draw` plus `get_image` may not run inside a frame on
   every platform (the web preview above all). P644a tests desktop, Android and web, and falls
   back to an awaited pass behind the loading card. The twin is the last fallback (slow, with
   `push_error`).
4. **The shader cannot run headless.** The twin is the reference, and the CI render test ties the
   shader to it. That test needs xvfb and Mesa on the runner. If they are missing, P644a stops and
   says so.
5. **The bake container drifts.** A new Ubuntu or Mesa build changes low bits. `prerender.sh`
   refuses to bake on it, and the move is an explicit re-bake row with a sheet for Michael.
6. **No non-linear grade.** P653's look used a post grade (contrast 0.12, saturation 1.15).
   ADR 0053 §4 drops it so the recolour stays exact. P656a and P656c tune the lights and
   materials instead, and the P656e sheet shows the result.
7. **Ground texture bandwidth.** The kit's density is twice today's ground, and it fills the whole
   screen. It is the same density as the sprites, and with no mipmaps it shimmers in the same way
   at zoom 0.75. P659's phone card is the check.
8. **Closed (2026-11-27): the frozen same-scene bands and P658's darker bodies.** The throwaway
   gate on c09c91be passed every frozen band (`heavy_tank` s3, `renew_tank` t2; numbers in P658's
   row). What remains is a design limit, not a risk: `black_edge_max` binds at iron #212427 and
   `light_left_min` at #25282B (Ironward), so no body tone goes darker than about #25282B.
9. **Closed (2026-11-27): TEAM_SHARE with the team colour on the turret and the side panels.** The
   gate read 43.2 % (`heavy_tank`) and 52.1 % (`renew_tank`), inside 30-65 %. Each model of P658
   is still banded by its own test.
10. **Effort.** About one P638-size row per building (P655's estimate). The 26 buildings are in 8
    rows of 2 to 7 buildings, so a row can run long. A row that runs over splits by building.
11. **Legal drift.** A Figma look reference used as a template, or one of the file's names, could
    creep in. ADR 0053 §6 and the review's legal lens guard against it. Nothing from the file is
    committed.
12. **Row numbers.** P656, P658 and P659 were handed out by the lead, and P657 is the rename lane.
    Parts use letter suffixes (P658a and P658b only if P658 splits), so they never take a number
    another lane holds (grep open branches before adding rows).
13. **The walls (2026-11-28, ADR 0053 §7 amendment): `MODEL_MATRIX` under batching.** The
    silhouette shader reads the unit's ground y from its sprite's own transform. If a driver
    (Compatibility on Android or WebGL2) does not give each batched sprite its own, the x-ray
    covers the wrong texels. P656d3's first commit checks it on desktop and the web preview and
    stops the row if it fails.
14. **Fog on walls steps per cell** while the ground fog is soft across one tile, and walls switch
    at the start of the satellite fade. Lever: Michael's look gate in P656d3; a third, half-dim
    state is the cheap step if he asks (rows only, no material).
15. **Page rows and memory.** The wall band takes up to 224 rows of the sorted page (2756 → at
    most 2980 of 3584 on the cross page) and about 3.7 MB, beside the building heads of
    P646b/P647b. `test_iso_atlas_budget` pins it; the building rows re-check their headroom.
16. **Readability behind walls.** Buildings get no silhouette: on Curlew 271 buildable cells lie in
    a wall's ring 1, so a 1 x 1 defence there shows only its top. Units are x-rayed; the bar, the
    pick and the selection frame still work. Michael's gate may ask for building silhouettes (a
    later row). Curlew's wellheads at (27, 19) and (27, 35) lose at most 3 px of their top corner
    to a wall two rows behind.
17. **The sort at a wall's tip.** A unit within half a tile of a raised cell's east or west tip may
    sort wrongly by a few px, as at a building's tip (ADR 0023 §2). Accepted.
18. **A main without silhouettes.** The flag keeps the walls off from P656d2 until P656d3, so the
    phone preview never hides units without a silhouette. A PR that turns the flag on early is a
    must-fix in review.

## Michael's answers
- 2026-11-26 (the lead's AskUserQuestion), verbatim: "Trinvis: terræn + én detaljeret tank
  (Recommended)". This gave rows P653 and P655.
- 2026-11-27, after P655, verbatim: "3D til terræn + bygninger, SVG-enheder".
- 2026-11-27, verbatim: "Vi kan starte der og så kan tanks laves til 3D senere når jeg har set
  det?" The lead answered yes. Units are SVG for now, and 3D units are decided in P659.
- 2026-11-27, verbatim: "Ironward (Recommended)". Nordværn becomes Ironward in all new text. Row
  P657 renames the existing text.
- 2026-11-27, to ADR 0053's seven questions, verbatim: "Godkend alle 7 (anbefalet)". The recommended answer to all
  seven; the ADR is accepted.
- 2026-11-28, after P656d's step 0 (the lead's question), Michael chose **option C**: real
  occlusion, raised rock walls in the y-sorted world that hide what is behind them, with a
  silhouette for what they hide. Verbatim: "husk nu vi skal lave det bedste spil". He rejected the
  cheaper view rule (raise only rock with rock or water behind it). ADR 0053 §7's amendment; rows
  P656d1-P656d5.
