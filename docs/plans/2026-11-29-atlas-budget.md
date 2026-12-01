# Plan: the sorted page's budget (relief, missions, later art)

Date: 2026-11-29. Author: architect, on branch `claude/atlas-budget-plan` (base `main` at
de2a2026). Decision draft: ADR 0027, "Amendment (2026-11-29, P740): the budget per match class and
a lit-only relief band" (**proposed**). Row ids P740-P745 are new; the lead may renumber them.

## Goal
`PAGE_SORTED` (one 4096 px wide texture for the whole y-sorted world, ADR 0023 §2) is nearly full
on the largest match, a cross-faction skirmish on a relief map. Make room for the rows in flight
(P688c, P688d, P728, P644d, P687d) and the next units and mission content without a second sorted
page, a lower bake scale or a look change, and guard the budget with tests that compute every
match the game can start.

## Where the page is today (measured)
Every figure is rows at bake scale 1.0, 16 KiB of RGBA8 per row (4096 x 4 B). A page is as tall as
its shelves (`RuntimeAtlas.build_images`), so memory follows the rows used, not the 4096 cap.

| Part of the sorted page | Rows | Source |
| --- | --- | --- |
| Frames, cross-faction (both rosters, neutral and select sheets) | 2768 | `TODAY_CROSS` |
| Relief band on `main` (98 pieces incl. props, lit + dim) | 764 | probe, = `test_props` pin |
| Band with P688c's pieces (9f9ee95a's 38 ramp and corner keys over main's kit) | 798 | probe |
| The same band, lit copies only | 454 | probe |
| The same band, no props: lit + dim / lit only | 687 / 390 | probe |
| Shelf-packing waste of the 798 band (its area bound is 745) | 53 | probe |

The brief's "826 with props" is an earlier P688c round; 9f9ee95a's own commit says 798. On 798,
P688c fits now: 2768 + 798 = 3566 of 3584 (cap 768 -> 816, 18 rows left).

Probe method (the scratchpad, not committed): `git archive` copies of `main` and of
`claude/p688c-away-r3b`, imported, then a `SceneTree` script that calls `WallLayer.load_pieces`,
`IsoAtlas.wall_band` and `IsoAtlas.band_rows`. The draw calls come from a scratch Godot 4.7.2
project under xvfb (Compatibility, Mesa llvmpipe), with
`RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME` read on frame 6. Batching is Godot's canvas renderer
and not the driver, so the counts carry to GLES3 phones. No timing was taken.

| Case (one y-sorted parent, one texture unless said) | Draw calls |
| --- | --- |
| 150 sprites, white | 1 |
| 150 sprites, `self_modulate` (or `modulate`) alternating white / dim | 150 |
| 150 sprites, two textures alternating | 150 |
| 40 row nodes x 4 pieces, dim as a per-command colour in `_draw()`, units between the rows | 1 |
| 40 row nodes x 8 cells as `RenderingServer` canvas items, 3 rects each, per-command colour | 1 |
| 40 row nodes of page B with units of page A between them | 80 |
| 40 row nodes x 4 `Sprite2D`, `self_modulate` alternating | 161 |

So ADR 0055 §9's lever "dim by `self_modulate`" does **not** keep one batch. A colour on the draw
command does.

## The options

### (a) A second sorted page
- Every switch between two textures in sort order costs one call (measured: 150 of 150
  alternating, 80 for 40 relief rows with units between them).
- The least bad split puts the relief on page B. It costs about 2 calls per visible diagonal row
  holding a unit or a building. That is 45 rows in landscape and 80 in portrait at zoom 1.0, and
  60 or 107 at zoom 0.75, so about +90 to +210 calls on relief maps against the forecast of
  18 / 19 / 25 (`PerfBases.CALLS_FORECAST`, `CALLS_STRIKE`, `CALLS_WORST`).
- A faction split is worse: units of both sides interleave wherever they fight, which can mean
  one call per unit.
- It breaks the page rule of ADR 0023 §2 and ADR 0036 §15, and rule 6's budget is judged on the
  phone card. **Rejected.**

### (b) Per-match sheet subsets
- **Half of it is already built.** `WorldSort.bake` bakes only the art ids the scenario registers
  (`_art_ids`: the spawns, the roster and the factions' rosters), and a sheet of a faction nobody
  plays is never collected.
- What is missing is in the **tests**. `test_iso_atlas_budget.gd` counts every sheet of the index,
  so P728's captives (types in no faction roster) moved the skirmish pin (+91) although no
  skirmish can show them.
- A cross-faction skirmish shows every sheet (all 48 are in the two faction rosters, checked), so
  (b) frees nothing for the worst skirmish. It does let missions be smaller: a mission registers
  only the types it can show, including types it unlocks later.
- **Taken as the guard** (P743), not as the lever.

### (c) The relief band only on maps with relief
- This is already the mechanism. The band is baked only when `WallLayer` sets `wall_loader`
  (`walls_enabled`), and P691 turns that into the per-map `MapDef.relief` opt-in.
- A flat map then has 816 rows free. The worst case, a generated relief skirmish, is unchanged.
- **Taken** (P691, as planned). P743 checks both classes.

### (d) A larger page or a larger budget fraction
- **Memory per row:** 16 KiB. A relief skirmish today uses 3566 rows (55.7 MiB). Page 2 uses 2602
  rows (40.7 MiB) and the ground page at most 8 MiB, so the textures total about 104 MiB. The bake
  holds the CPU image beside the upload, which is about +56 MiB for a moment.
- **3840** (15/16): +256 rows, +4 MiB. Michael allowed it "only if necessary" (ADR 0036 §15, P237
  note, 2026-11-11). It stays the reserve.
- **4096** (the whole page): +512 rows, +8 MiB. The run-time fit (`IsoAtlas.fit_scale`) drops the
  whole match to bake 0.875 the moment frames + band pass 4096. Other triads move the cross page by
  up to 40 rows (`OTHER_TRIADS_PX`), so 4096 has no tolerance left. **Rejected.**
- **A 4096 x 8192 page:** GLES 3.0 and WebGL2 guarantee only 2048. We have no device query and
  no fallback, and a refused upload is a black world. Memory would grow only by the rows used.
  **Rejected** until a device check row exists.

### (e) Trimming and shared frames
- **E1, the dim state as a draw colour (measured):** a cell's pieces become `RenderingServer`
  canvas items under the row node.
  - The dim state is the colour `(k, k, k, 1)` with `k = 1 - wall_shade / 255`, the same multiply
    `Image.adjust_bcs` bakes today.
  - The item modulate stays white and there is no material, so it is 1 call (measured).
  - The band drops its dim copies: 798 -> 454 rows (-344, -5.4 MiB).
  - Writes per fog change stay at most one per piece, as today.
  - Up to 2,400 relief `Sprite2D` nodes become canvas items, which is ADR 0055 §9's CPU lever.
  - Pixels: the filter is linear, so the colour times the lit texel equals the baked dim texel
    within 1/255 (the render test proves it).
- **E2, better packing:** B9 (in flight) packs the band tighter. On the lit-only band the area
  bound leaves about 80 rows to win. Packing frames and band in one layout (P744, conditional)
  would also reclaim the frame page's last shelf. Estimated -20 to -80 rows, not measured.
- **E3, shared frames:** slots are keyed by file path (`IsoAtlas._collect_sheet`), so a sheet that
  reads another type's files costs 0 rows. A mission type that looks like an existing one (ADR
  0056's holding building is a barracks copy) gets a `frames_of` alias (P745, conditional).
- **Not proposed:** building bodies are not trimmed today. ADR 0028's seam rule
  (`body_cut_row`) depends on whole bodies, the gain is unmeasured, and P306's trim already took the
  large win.

## Recommendation
**Primary: E1.** Draw the relief band's dim state as a per-command colour on per-cell canvas items
and bake the band lit only. This frees 344 rows on the worst page and costs no draw call, no
material and no look. Guard it with **(b)+(c) as tests**: the sorted page is checked per match
class (flat skirmish, relief skirmish, each mission), with the real band measured from the kit
instead of a cap constant. The 3840 reserve stays unspent. A second page, a taller page and the
whole 4096 are rejected.

### Forecast (sorted page, cross-faction, rows; budget 3584)
| Step | Frames | Band | Page | Left |
| --- | --- | --- | --- | --- |
| `main` today, relief on | 2768 | 764 | 3532 | 52 |
| + P688c (798 measured; cap 816) | 2768 | 798 | 3566 | 18 |
| + P742 (lit only, measured) | 2768 | 454 | 3222 | 362 |
| + P688d (estimate: at most one 70-row shelf, lit) | 2768 | <= 524 | <= 3292 | >= 292 |
| + P687d lifted shadows at part factor 0.5, 16 directions (P687c table: +243) | 3011 | 524 | 3535 | 49 |
| or P687d at 0.5 and 8 directions (+136) | 2904 | 524 | 3428 | 156 |
| Flat skirmish (no band, no P687d) | 2768 | 0 | 2768 | 816 |
| Relief mission, all types + one captive sheet (about +45) | 3056 | 524 | 3580 | 4 |

- **P644d** (Ironward buildings as PNG): 0 rows. P644a2 proved equal regions, and the exact
  `TODAY_*` pins catch any change.
- **A relief mission with every type** sits at the edge, so missions register only what they can
  show. An early mission without the space centres saves about 330 rows.
- **The next unit pair** (about +100 rows each, P280/P291/P292) on a relief skirmish after a
  16-direction P687d is the first row that needs the 3840 reserve. That is about three pairs.
  After it: P744, then a look trade put to Michael. That is not today's question.

## Affected modules
- `game/view/WallLayer.gd` (pieces as canvas items, state as a colour), `game/view/IsoAtlas.gd`
  (`wall_band` lit only, `wall_region(key)`, the cap), `game/view/WorldSort.gd` (`art_ids` public,
  the bake key unchanged).
- Tests: `tests/view/` (wall, relief, ramp, props, atlas budget, page fit), a new
  `tests/view/test_page_classes.gd`, and `tests/render/` (CI-only, under xvfb).
- Never `game/sim`, `native/`, `game/ai`, `data/` balance. No Command, no state, no hash, no
  `defs_hash`; the goldens stay.

## Command and data changes
None. `IsoSheetDef` gains `mission_only` through P728 (already in flight), and later `frames_of`
(P745, only if a mission type needs it). Both are art data, not balance.

## Test plan (what is proven headless)
- **Page per class** (P743, headless, `IsoAtlas.planned_page` + `band_rows`, nothing rasterised).
  For each class: frames + band <= 3584, each pinned, for the cross pair and both mirrors.
  - Flat skirmish: the sheets of the faction rosters plus the neutral and select sheets, no band.
  - Relief skirmish: the same frames plus the band `WallLayer.load_pieces` builds, for the
    standard kit and every look that ships one.
  - Missions: each scenario of the mission catalog, its own `art_ids`, plus the band when its map
    has relief. Until the first mission scenario exists: all sheets (`mission_only` too) plus the
    band.
- **Data:** a `mission_only` sheet's type is in no faction roster, and every other sheet's type is
  in one.
- **One budget constant** for the tests (`tests/view/support/page_budget.gd`: 3584, the 40-row
  triad tolerance). The stale `CROSS_FRAMES` 2756 of `test_sorted_page_fit.gd` (it leaves out the
  select sheet that `WorldSort.bake` bakes) moves into the class suite.
- **E1, headless:**
  - Each drawn cell owns at most `WallKit`'s piece count of canvas items, all of `PAGE_SORTED`'s
    texture, item modulate white, no material.
  - A fog change writes at most one command set per piece, and nothing runs per frame.
  - `state_colour(DIM, shade)` is `(k, k, k, 1)`.
  - The canvas items are freed on rebuild, on a new match and at exit (an owned-RID counter back
    to 0).
  - No `dim:` key is on the page.
  - The band pins re-pinned (454 with P688c).
- **E1, CI only** (`scripts/ci/run-render-tests.sh`, ADR 0053 §9's job): every lit piece drawn
  with the dim colour matches `adjust_bcs`' copy within 1/255 per channel. A relief scene with
  units between the rows draws the sorted world in one call.
- **Not proven headless:** draw calls and pixels (the render job), phone memory and frame time (the
  phone card, P692).

## Rows
Each row is one small PR (under about 400 production lines).

| Row | Owner | Depends | What | Prod lines |
| --- | --- | --- | --- | --- |
| P740 | architect | - | This plan and the ADR 0027 amendment (proposed). On acceptance: dated notes in ADR 0053 (A5, A6) and ADR 0055 §9 | docs |
| P741 | gameplay-dev | P740 accepted | **Relief pieces as canvas items.** `WallLayer` draws each cell's pieces as `RenderingServer` canvas items under its row node (draw index = today's child order, `clip_uv` off as `Sprite2D`'s default) and still draws the dim regions. Pixel-identical, no page change. `sprite_count` becomes `piece_count`; the sandbox print follows | ~250 |
| P742 | gameplay-dev | P741, P688c (or before it; the second to merge re-pins) | **Lit-only band.** `wall_band` bakes lit only, `wall_region(key)` loses `dim`, the dim state is `state_colour`, cap 768 -> 640 (lit). Band pins re-pinned; the render test from the test plan | ~120 |
| P743 | qa-engineer | P742; P728's `mission_only` if merged | **Page budget per match class** (test plan above). `WorldSort.art_ids` public static; one test budget constant; `test_sorted_page_fit.gd` and `test_wall_atlas`'s sum test folded in | ~15 |
| P744 | gameplay-dev | P743; conditional | **One layout for frames and band**, only when a class comes within 64 rows of 3584. Regions stay per match; the no-jump tests rerun. **Done (2026-12-01):** one skyline over frames and band, tallest first (`RuntimeAtlas.joint_layout`), not only the last shelf: keeping the frames on shelves won 3-16 rows, the skyline 70-110 rows per class (mission cross room 525 -> 636). The select-sheet guard plans the page with `IsoAtlas.planned_page`'s `band` | ~90 |
| P745 | art-director | the first mission type that copies an existing look; conditional | **`frames_of` alias:** a sheet reads another art id's files, 0 rows | ~60 |

### Order against the rows in flight
1. **P688c** merges now if its band is 798 (cap 816, 3566 rows). If its own pin says more than 816,
   it waits for B9 or P742.
2. **B9** in either order. After P742 it still wins rows on the lit-only band.
3. **P728** merges now with `mission_only`: the skirmish pins do not move. The relief missions
   (P715, P731) depend on P743.
4. **P741 -> P742** after P688c, so the band is re-pinned once with the corners.
5. **P688d** after P742 (its pieces cost lit rows only).
6. **P644d** any time; 0 rows, and the exact pins guard it.
7. **P743** after P742, before P687d, P715 and P731.
8. **P687d** after P692 as planned, measured against the relief class.

## Risks
- **Draw order inside a row:** canvas items under the row node must keep today's child order
  (face, top, rim; props after the cell's pieces; trees back to front). P741's tests read the
  draw index.
- **Leaked RIDs:** canvas items are not nodes, so a missed free leaks. P741's owned-RID counter
  and the exit log are the guard.
- **Pixels:** if the render test shows more than 1/255 (a premultiplied path, say), P742 stops.
  The fallbacks are B9 plus the 3840 reserve, and Michael hears about it.
- **Estimates:** P688d and the per-mission figures are estimates. P743's pins are the truth, and
  a row past a class budget stops there.
- **Scope:** no new page kinds, no texture compression (VRAM-compressed atlases blur key colours
  and need a format check per device), no runtime material.
