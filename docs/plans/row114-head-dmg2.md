# Plan: a turning head counts at KRITISK (row 114)

Date: 2026-12-08. Author: architect, on branch `claude/row114-kritisk-head` (base `main` at
b5dbf77b, row 98's atlas trim merging). Sub-rows 114a-114c are new; the lead may renumber them.
Decisions marked **Michael** need his yes on the before/after sheet.

## Status (2026-12-09)
- 114a and 114b merged. **114c landed 2026-12-09** with D2' (Michael, 2026-12-08) and path A: the rule,
  the Ironward `head_dmg2` and the pins; the Facet towers got theirs with P647b (PNG, not SVG), so no
  SVG `head_dmg2` was ever shipped. ADR 0029's section 5 amendment and ADR 0053's row 114c note hold
  the numbers. HOW_TO_PLAY's wording waits for Michael.

## Goal
Michael's rule (relayed by the lead): a turning head counts in the KRITISK rule of ADR 0029 §5
("the KRITISK picture keeps 20-50 % of the intact picture's team colour"):

    share = (dmg2 picture team + head team) / (intact hull team + head team)

Where the head pushes a building over 50 %, its team ring is charred at KRITISK and its barrels
stay. This needs a `head_dmg2` part: 16 head frames with the ring charred, which the view swaps
in at damage stage 2. The four head buildings are `defence_turret`, `fossil_aa` (Ironward, PNG
since P646b), `renew_defence` and `renew_aa` (Facet, SVG until P647b).

## Measured on main (the lead's probe, `share.gd` in the session scratchpad)
| Building | Hull only | With head d06 | With head mean / worst | Head ratio r = h/I (worst) |
| --- | --- | --- | --- | --- |
| `defence_turret` (PNG) | 28.1 % | 47.5 % | 49.2 / 50.6 % | 0.46 |
| `fossil_aa` (PNG) | 30.5 % | 64.0 % | 63.6 / 64.0 % | 0.93 |
| `renew_defence` (SVG) | 24.2 % | 47.3 % | 51.0 / 53.5 % | 0.63 |
| `renew_aa` (SVG) | 36.1 % | 55.5 % | 55.8 / 56.4 % | 0.47 |

r is derived from the worst column: `(hull + r) / (1 + r) = worst`.

All four exceed 50 % in some direction when the ring is kept. With the ring wholly charred, the
share is `hull / (1 + r)`:

| Building | Share, ring wholly charred | Result |
| --- | --- | --- |
| `defence_turret` | 19.3 % | fails |
| `fossil_aa` | 15.8 % | fails (it is the "48.2 % floor" the other way round) |
| `renew_defence` | 14.8 % | fails |
| `renew_aa` | 24.6 % | passes |

So the head part alone does not settle three of the four buildings: see D2.

## Decisions in this plan
- **D1. Measured in every direction, worst case** (the lead's recommendation, taken). The head
  turns in play, so every one of its 16 frames is seen at KRITISK, and both bounds must hold for
  each one. With a charred ring, the binding direction for both bounds is the one with the most
  visible ring. At d06 only, `defence_turret` and `renew_defence` would pass with an intact
  ring, but they read 50.6 % and 53.5 % when turned. **Michael.**
- **D2. The whole ring is charred, and the body keeps more team where the floor needs it.**
  This is the literal reading of the decision.
  - `head_dmg2` then carries no team colour at all, so its test is simple ("no key px, no
    coverage").
  - The 20 % floor then needs hull-only KRITISK of at least `20 % x (1 + r)`, and at most 50 %:

    | Building | Hull-only floor | Today | Change |
    | --- | --- | --- | --- |
    | `defence_turret` | 29.1 % | 28.1 % | about one point more |
    | `fossil_aa` | 38.6 % | 30.5 % | needs more |
    | `renew_defence` | 32.6 % | 24.2 % | needs more |
    | `renew_aa` | 29.3 % | 36.1 % | none |

  - The art-director re-poses those three `dmg2` poses, hiding less of the body's team band
    (e.g. one band group charred instead of hidden). The cut row may move, and the PR re-measures it.
  - **Alternative D2'**: split each ring into two stacked prims and char only the upper one, so
    about half the ring's team stays and no body pose changes. The share holds for any kept
    fraction x in:

    | Building | Kept fraction x |
    | --- | --- |
    | `defence_turret` | 0.02-0.98 |
    | `fossil_aa` | 0.09-0.71 |
    | `renew_defence` | 0.13-0.91 |
    | `renew_aa` | at most 0.80 |

  - D2' costs a seam stroke on the intact Facet SVG head until P647b, and `head_dmg2` stays keyed.
  - **Michael picks D2 or D2'** on the before/after sheet.
- **D3. Head-group damage moves are `char` only, at 75 % or more.**
  - `hide`, `shift`, `turn` and `blow` would change the head's silhouette, its boxes and its
    barrels.
  - 75 % is `BakeBuilding.CHARRED_FROM`, so the SVG and the bake char the same faces. The
    constant moves to `ArtModel`, and `BakeBuilding` reads it from there.
- **D4. A PNG sheet's KRITISK is measured on its published PNGs, an SVG sheet's on its model's
  raster.** ADR 0053 already says KRITISK "is measured on the composed stage" for PNG.
  - Today `key_share(model, 2)` rasterises the ArtModel's SVG for every id, including owned ids
    whose SVG never ships.
  - The model measure stays for SVG ids and crafted models.
- **D5. `head_dmg2` is a full head frame at part factor 1.0, with the head's canvas, anchor and
  boxes.**
  - It is not a damage patch: it is not in `IsoAtlas.DAMAGE_PARTS` and it has no cut.
  - The view swaps the head sprite's base: no new sprite and no new dress.
- **D6. The rule text is amended, not rewritten.**
  - ADR 0029 is accepted, so it gets a dated "Amendment (row 114)" appended to §5, which keeps
    the old sentence.
  - ADR 0053 gets a row 114 implementation note with the numbers, and STYLE.md's "Key share" is
    edited (it is not an ADR).

## Affected modules
- **Tools (114a).**
  - `tools/artgen/ArtModel.gd`:
    - `HEAD_DMG2`;
    - `frame_parts` adds it after the damage parts for a building whose `dmg2` pose chars a
      head group;
    - `frame_prims(HEAD_DMG2, 0)` returns the head's primitives posed by those moves;
    - `group=` is allowed on a building's head primitives (a turret stays refused);
    - `_damage_problems` knows head groups, and refuses a non-`char` move, a char under 75 %, a
      head char without a hull change, and a charred team face that stays in the band (as today).
  - `tools/artgen/ArtGen.gd`: `all_shots` shoots `head_dmg2` like `head` and copies the head's
    `Layout`, so the canvas and anchor are equal by construction.
  - `tools/artgen/ArtSheet.gd`: nothing structural. `_boxes` and `_png_boxes` are generic over
    16-direction parts, so the boxes are 16 for `head`, then 16 for `head_dmg2`, in file order.
  - `tools/artgen/IsoSheetDef.gd`: doc lines only. `origin` falls through to the anchor (the
    pivot), `has_boxes` is true (`counts` 16), `frame_box`'s walk counts the head's 16 first,
    and `keyed` is true.
  - `tools/prerender/BakeBuilding.gd`: a `head_dmg2` arm. It takes the head primitives posed by
    `frame_prims`, builds the charred ones in `CHAR`, and builds the head detail parts as
    `pose_material` says.
  - `tools/prerender/bake_model.gd`: `_parts` adds `head_dmg2`, and `_frames` bakes it at part
    factor 1.0 in every direction with `--dirs all`. The manifest and `--publish` are generic.
    `BakeCard` stays intact (head d06).
- **View (114b).**
  - `game/view/BuildingDamage.gd`:
    - `HEAD_DMG2`;
    - `head_part(sheet, stage)`: `head_dmg2` when `picture` is KRITISK and the sheet has the
      part, else `head`;
    - `cost` gains a head write (+1 for a sheet with a head that changes part).
  - `game/view/BuildingLayer.gd`:
    - `Entry.head_part` (a StringName constant, no allocation);
    - `_turn_heads` and `_sweep_heads` show `entry.head_part`;
    - `_write_stages` sets it and re-shows the head at `head_dir` plus the idle sweep.
  - `game/view/art_gallery_build.gd`: the Stage button shows `head_dmg2` at KRITISK.
  - **Unchanged, checked:**
    - kicks and recoil (`_kick_heads` moves the position only);
    - `RigLife` (frame offsets only);
    - `BuildingCollapse` (hides the head);
    - `GhostLayer` (the placement ghost is intact);
    - `GhostMemoryLayer` (a remembered building draws no head today; if a later row adds one,
      it takes `head_part(sheet, remembered_stage)`);
    - `RepairArt` (units' hull and turret only);
    - `art_gallery_iso.gd` (it shows no building damage).
- **Tests and art (114c).**
  - `tests/art/artgen_v5_support.gd` and its callers.
  - The four ArtModels and the two Ironward detail bakes.
  - The Facet SVG frames (generated).
  - The page pins, STYLE.md, ADR 0029 and ADR 0053, and `docs/HOW_TO_PLAY.md`
    (`buildings-badly-damaged`: "a defence's gun keeps its barrels and its team ring is
    scorched").
- **Never touched:** `game/sim`, `native/`, `game/ai`, `data/` balance, Commands, the snapshot,
  `defs_hash`, the goldens.

## Command and data changes
None.
- `IsoSheetDef.parts` gains `head_dmg2` on the four sheets, with 16 more boxes each. That is
  generated art data.
- The ArtModels gain `group=ring` on the head team prim and `dmg2 0 ring char 100`. Under D2 they
  also get the body re-poses; under D2' they get the split ring instead.

## How the share is measured (114c, `artgen_v5_support.gd`)
The share is `kritisk_shares(model, sheet = null) -> PackedFloat32Array`: one value per head
direction (16), or one value for a building without a head, which is today's number. Head team is
summed beside the body, not composited: the head's cover of the body is ignored. Both terms are
read in the same medium.
- **PNG sheet** (`sheet.png`), with `cov` = `TeamRecolour.coverage`, for d = 0..15:
  - `I_d = cov(hull) + cov(head_d)`;
  - `K_d = cov(hull rows >= cuts[1]) + cov(dmg2) * canvas_area / png_area + cov(head_dmg2_d)`.
  - `canvas_area / png_area` is the exact raster ratio, not 1/0.75².
- **SVG sheet or crafted model** (`key` = `key_pixels` at `SCALE` 0.5):
  - `I_d = key(stage_image(model, 0)) + key(head_d)`;
  - `K_d = key(stage_image(model, 2)) + key(head_dmg2_d)`.
  - The head frames are rasterised from the model's shots (`ArtSvg.frame` of the shot's polys),
    so crafted models need no files.
- **`share_problems(model, sheet = null)`** reports every direction outside the band.
  `SHARE_BANDS[1]` stays the 15-55 % transition until P647b. The four head buildings are held to
  the rule itself, `SHARE_RULE = (0.20, 0.50)`, now. P647b folds the band into the rule for all
  26 buildings.

## Test plan (all headless)
- **114a, crafted models** (`tests/art/test_artgen_head_damage.gd`, new):
  - A building with `dmg2 0 ring char 100` has `head_dmg2` in `frame_parts`, with 16 directions.
  - Its `Layout` equals the head's.
  - The sheet's parts are `hull, head, dmg2, head_dmg2, shadow`.
  - `boxes` has 32 entries.
  - `frame_box(head_dmg2, d)` is the d-th box after the head's 16.
  - `has_frame` and `directions` are right.
  - Refusals: a turret group; `hide`, `shift` or `turn` on a head group; `char 60` on a head
    group; head moves with no hull change.
  - A model without head moves writes byte-identical files: `test_artgen`'s fresh-run check and
    `gen-art.sh --check` are clean on main's models.
  - `test_bake_building`: the `head_dmg2` mesh has the ring's triangles in `char` and every
    other batch equal to the head's.
  - `bake_model._parts` lists `head_dmg2` for such a sheet.
  - `IsoAtlas.part_factor(&"head_dmg2") == 1.0`.
  - A fixture sheet collects 16 more keys per player, with regions equal in size to the head's.
- **114b, view** (fixture sheet with `head_dmg2`; `tests/view/test_building_layer_heads.gd` and
  `test_building_damage*.gd`):
  - At KRITISK the head shows `head_dmg2`'s base for the current direction and sweep frame.
  - Turning at KRITISK stays on `head_dmg2`.
  - A repair back over the line shows `head` again.
  - A hidden building swaps when it is shown again.
  - A sheet without the part keeps `head`.
  - `cost` includes the head write, and the stage writes stay within `damage_building_writes`.
  - The head's position (rest plus kick) is unchanged by a swap.
  - The gallery's Stage button shows `head_dmg2` at KRITISK.
  - No node is made per frame.
- **114c, real art** (`tests/art/test_head_kritisk.gd`, new):
  - All 16 shares of each of the four buildings are within 20-50 %.
  - `head_dmg2` has no team: coverage 0 on PNG, 0 key px on SVG (D2).
  - **Barrels kept:**
    - the ring mask is the head's team px (coverage > 0 or key band), grown by 1 px for the
      anti-aliased edge;
    - outside that mask, `head_dmg2` equals `head` exactly (SVG raster) or within 1/255 per
      channel (PNG; the PR pins the bound it measures);
    - the alpha is identical everywhere;
    - every ring px is out of the key band.
  - `head_dmg2`'s boxes equal the head's.
  - `test_prerender_head_boxes`, `test_prerender_manifest` and `test_recolour_real_bakes` (no
    sentinel left) cover the new frames.
  - The callers move to `share_problems(model, sheet)`: `test_anti_air_art`,
    `test_engineering_art`, `test_airfield_art`, `test_repair_building_art`,
    `test_fossil_damage_stages`, `test_renew_damage` and `test_space_centres`. The sheet-shape
    asserts (`parts`, `boxes.size()`) in the first one move too. `test_artgen_v5_points` keeps
    the model path.
  - The page pins are re-pinned with a comment line each ("Row 114: +N, head_dmg2 ..."):
    - `test_page_classes.gd`: the flat, relief and mission pages and the four rooms;
    - `test_iso_atlas_budget.gd`: `TODAY_*`;
    - `test_mission_only_sheets.gd`: `CROSS_FRAMES` and `MISSION_PAGE_ROWS`.
- **Not headless:** the look (Michael's before/after sheet), the recolour pass on a phone, and
  `atlas_bake_ms` (+32 to 64 small keyed frames per player; CI reports it).

## Page budget (sorted page, rows at bake 1.0, budget 3584, P744 floor 532 = band 468 + 64)
Estimates are area bounds over 4096 px. The PR's pins are the truth.

**The rows each change adds:**
- **`head_dmg2`, keyed per player:**
  - Ironward: head boxes 16.6 + 24.0 = **+41 rows a player**;
  - Facet: 29.3 + 37.0 = **+66 rows a player** (SVG boxes; the PNG alpha boxes of P647b are
    within a few rows).
  - With shelf waste, the cross pair gives about **+115**, close to the lead's 43 + 69.
- **P647a (Facet 2x2 to PNG).** After row 98, a PNG `anim` is trimmed frame by frame.
  - The SVG anims are whole canvases today. Measured on the models' inked bounds, the trim gives
    `renew_power` -18.5, `renew_radar` -30.4 and `renew_drone_dock` -19.9, about **-69 in the
    cross pair** and -135 in the Lumen mirror (their frames carry team, so they are already per
    player).
  - The `renew_barracks` anim has no team and becomes keyed (+0.3 per extra player).
  - Hull and `dmg2` stay about the same: P646a moved the cross by 0 and the Derrick mirror by +9,
    before row 98.
  - Only half of the trim is counted below.
- **P647b (Facet heads to PNG):** P646b's pattern (cross -4 for two heads, tight alpha boxes),
  so about -4 in the cross pair and -8 in the Lumen mirror.

**Kit rooms:**

| Class (room = 3584 - 40 - page + band) | After row 98 | + P647a (half of -69) | + P647b | + row 114 | Floor 532 |
| --- | --- | --- | --- | --- | --- |
| Mission cross, every sheet (binding) | 733 | 768 | 772 | **~657** | holds, +125 |
| Relief cross | 813 | 848 | 852 | **~737** | holds |
| Relief Derrick mirror | 895 | 895 | 895 | **~809** (+2 x 41 + waste) | holds |
| Relief Lumen mirror | 821 | 889 | 897 | **~759** (+2 x 66 + waste) | holds |

- **Without any P647a credit**, the mission cross is still about 733 + 4 - 115 = **622**, which
  clears the floor. Row 114 does not need P647a first.
- **The flat pages** stay far under the budget (cross about 2710 + 115 - 39 = 2786).
- **Levers, only if a pin says otherwise:**
  - **L1, `head_dmg2` as a diff crop:** its boxes become the bounds of the px that differ from
    the head (the ring and what lies over it), drawn as an overlay child of the head at KRITISK.
    The same PNGs and the same px; an estimated 60-75 % fewer rows; one more sprite per head
    building. Unmeasured.
  - **L2, team-free parts unkeyed:** `IsoSheetDef.keyed` returns false for a part whose model
    proves it has no team (D2 makes `head_dmg2` one). This saves only in the mirrors (Derrick -41,
    Lumen -66), never in the cross classes. Row 98 dropped this lever for anims.
  - **L3: the 3840 reserve** (Michael's).
  - **Rejected:** 8-direction or 0.75-factor `head_dmg2`. The head would visibly jump or blur at
    the swap.

## Rows (each one PR; production lines exclude tests, fixtures and art)
| Row | Owner | Depends | What | Prod lines |
| --- | --- | --- | --- | --- |
| 114a | art-director (tools) | main | **The part in the tools:** ArtModel head-group `char`, ArtGen shot, sheet and box order, `BakeBuilding`/`bake_model` arms, the `CHARRED_FROM` move. No shipped model uses it, so no generated byte changes | ~110 |
| 114b | gameplay-dev | main (in parallel with 114a: it needs only the part name and a fixture sheet) | **The view swap:** `BuildingDamage.head_part` and `cost`, `BuildingLayer` (turn, sweep, stage writes), the gallery's Stage button | ~60 |
| 114c | art-director + qa-engineer | 114a, 114b, and the order below | **The rule and the art:** see the list after the table | ~0 (test support ~90) |

114c contains:
- **The four ArtModels:** a `ring` group and its char; the body re-poses under D2, or the split
  ring under D2'.
- **Ironward:** a re-bake (`prerender.sh --publish --dirs all`) of `head_dmg2` x 16 x 2, and of
  `dmg2` where it is re-posed; the manifest and the CREDITS rows.
- **Facet:** `gen-art.sh` writes `head_dmg2` x 16 x 2 as SVG.
- **The rule:** the support, `test_head_kritisk`, the callers and the pins.
- **The docs:** STYLE.md "Key share", the gallery line ("a defence's `Head` shows `head_dmg2` at
  KRITISK"), the ADR 0029 §5 amendment, the ADR 0053 row 114 note, and HOW_TO_PLAY.
- **The before/after sheet to Michael** before the merge.

**Order against P647a and P647b (recommended: path A):**
1. 114a and 114b in parallel now.
2. 114c next, with Facet `head_dmg2` born as SVG. The rule then lands once for all four buildings,
   with no exemption list. The cost is 32 generated SVG frames that P647b deletes, and one more
   re-pin.
3. P647a in any order: it touches no head. The second of P647a and 114c to merge re-pins.
4. P647b after 114a, so its bake writes Facet's `head` and `head_dmg2` from the ArtModels that
   114c posed. Its gate gains the head rule (already in the support), and it restores 20-50 % for
   all 26 buildings.

**Path B**, if P647b is already in review when 114a merges:
- Facet's ring pose and its PNG `head_dmg2` go into P647b.
- 114c follows P647b for Ironward, the rule and the pins.
- This path needs no exemption either.

Do not land the rule while a head building lacks `head_dmg2`.

**Before the 114c merge**, Michael gets one before/after sheet at zoom 1: the gallery's Build
page, KRITISK, each of the four buildings at d06 and at its worst direction, main against the
branch. Under D2 it also shows the re-posed bodies.

## Risks
- **The floor (D2):** the body re-poses move three approved `dmg2` pictures (`defence_turret`
  and `fossil_aa` were approved today). Michael sees them on the sheet; D2' is the fallback.
- **Bake noise at the ring's edge:** charring the ring could shift neighbouring px by more than
  1/255 (anti-aliasing, SSAO is geometry only). The 1 px grown mask absorbs it. If not, 114c pins
  the measured bound and says so, and it never widens the mask past 2 px.
- **The PNG measure (D4) re-reads every owned building.** ADR 0053's notes put all of them at
  22.7-45.0 %, inside both bands. A failure stops 114c and goes to the lead, not to a wider band.
- **Suites that walk every part** (about 30 under `tests/art`, e.g. readability, frames, cards,
  same scene) may meet a team-free 16-direction part for the first time. 114a's crafted sheet
  surfaces them before the real art does.
- **Estimates:** the P647a credit and the packing waste are estimates. A class pin under 532 stops
  the row at L1.
- **Scope:** no head on the remembered ghosts, no head damage on vehicles' turrets, no new stage.
