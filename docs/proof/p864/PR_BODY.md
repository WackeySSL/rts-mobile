## P864: the HQ vehicles' brace frames (ADR 0063 §9, answer 4 A)

Plan row P864 (docs/plans/2026-11-30-hq-vehicle.md). P863's fold-out showed the hull's own frame for the three brace steps (a fixture). Now the Spudder and the Hubcar brace for real, in one heading, before the Headquarters rises. Art and view only; no sim, no format change.

### What changed (production about 160 lines)
- Stacks on #962 (the `UnitLayer.Rig` → `UnitRig.gd` split, merged); UnitLayer is 985 lines after this row.
- **Artgen: a one-heading pose part `brace`** (`tools/artgen/ArtModel.gd`, `ArtMove.gd`, `ArtSheet.gd`, `IsoSheetDef.gd`): source `hull`, 3 frames, in ONE direction pinned by the model line `brace heading 8` (`IsoSheetDef.brace_dir`), so the atlas holds 3 frames per side, not 48. A heading outside 0-15, a missing heading line or `brace` on a non-vehicle is refused.
  - **Not in the plan: a `stretch <axis> <factor> <px> <py> <pz>` pose move** in `ArtMove`, so the Spudder's beams run out and its jacks reach the ground; faces keep their normals.
- **The deploy heading:** `deploy_heading_degrees` 45 → `UnitLayer.frame_of` → d08 = `ArtGen.yaw(8)`; `tests/art/test_artgen_brace.gd` holds the art heading to `data/life_settings.tres`.
- **Models** (poses on the existing groups; the stowed hull frames are byte-identical; team panels unchanged):
  - Spudder: f0 the outrigger beams run out sideways; f1 the jacks stretch to the ground and the hull lifts 0.06 tile; f2 the lattice mast turns 12° about its hinge.
  - Hubcar: f0 four pads drop; f1 the body settles 0.04 tile; f2 the solar petals fan (14/28/42/56°).
- **View:** `DeployView.brace_dir` (the part's one direction); new `game/view/BraceHull.gd` dresses the Hull sprite for the brace part and back and brings the damage overlays along (their scale and texels); `UnitLayer._show_brace` uses both. Gallery row in `art_gallery_iso.gd`.
- **Docs:** `assets/art/STYLE.md` one brace bullet per side and log row v1.103; `assets/CREDITS.md` the Spudder and Hubcar rows extended (own artgen frames, © AppCode ApS, ADR 0046).

### Screening (Legal)
Both brace sequences were checked frame by frame against C&C's MCV and other games' HQ trucks: no cab-forward truck, no crane boom or folded arm, no jib or hook, no lid that opens, no yellow-grey livery. The Spudder is a tracked oilfield crawler whose outriggers extend sideways and whose lattice mast tilts off its rest; the Hubcar is a six-wheel flatbed whose hex glass hub's plates fan in a stack. Neither shows a body unfolding into a base: both read as stowed gear working loose. All art is our own artgen output from in-repo models.

### Re-pins (exception 34; P864's 6 brace frames, measured on main after #951, #962, P798, P818, P766)
| Pin | Main | P864 |
| --- | --- | --- |
| `FLAT_CROSS` / `TODAY_CROSS` | 2901 | 2954 (+53) |
| `FLAT_MIRROR_DERRICK` / `TODAY_MIRROR_DERRICK` | 2912 | 2934 (+22) |
| `FLAT_MIRROR_LUMEN` / `TODAY_MIRROR_LUMEN` | 2725 | 2736 (+11) |
| `MISSION_CROSS` | 3019 | 3040 (+21) |
| `ROOM_RELIEF_CROSS` | 643 | 590 |
| `ROOM_RELIEF_MIRROR_DERRICK` | 632 | 610 |
| `ROOM_RELIEF_MIRROR_LUMEN` | 819 | 808 |
| `ROOM_MISSION_CROSS` | 525 | **504** |
| `CROSS_FRAMES` (`test_mission_only_sheets`) | 2896 | 2912 (+16) |
| `MISSION_PAGE_ROWS` | 3414 | 3470 |
| `test_iso_atlas` frame sum | | +6 |

The relief rooms stay above the P744 floor (440-row band + 64). **The mission cross room is now exactly at the floor (504):** the next sheet that grows the mission page needs P744 (or a trim) first.

### Tests
- New `tests/art/test_artgen_brace.gd` (5): the one-heading part, its 3 frames and boxes, the heading equal to the view's, the refusals.
- `tests/view/test_deploy_view.gd` (16): a real brace part shows f0/f1/f2 in d08 with the Hull dressed for it and restored after; a damaged Spudder keeps its overlays' drawn size and its texels follow the part through the brace and back (run at bake scale 0.6, where the brace and hull rasters round apart; each line of `BraceHull.dress` removed fails it).
- `tests/art/test_artgen_frames.gd`: the two HQ vehicles join the posed list.

### VERIFY SUMMARY
```
===== VERIFY SUMMARY =====
godot:  4.7.2.stable.official.ed1daf0bf
commit: 48452f7a7
tests:  not run here (--no-tests; the shard jobs run them)
smoke:  18 s (run-sim-smoke.sh --matches 3)
RESULT: GREEN
```
Suites run alone on the merged tree (48452f7a7), all green: test_inner_classes_extend_engine_classes 9, test_vehicle_damage 19, test_artgen_poses 11, test_art_gallery_iso 8, test_building_doors 12, test_life_settings 6, test_unit_layer 16, test_unit_layer_turn 6, test_global_class_new_scan 2, and before the merge: test_artgen_brace 5, test_artgen 11, test_artgen_sheets 12, test_artgen_frames 20, test_hq_vehicle_art 8, test_deploy_view 16, test_page_classes 5, test_iso_atlas_budget 9, test_iso_atlas 16, test_mission_only_sheets 7, test_art_assets 11, test_art_gallery_build 11, test_neutral_sheet 9; also test_artgen_boxes, _poses, _doors, test_art_gallery_iso, _units, _pages, test_unit_layer_turn, test_iso_atlas_trim, test_trim_sites, and the split's suites (test_unit_layer, _rows, test_air_layer, test_fog_hiding, test_selection_rings, test_global_class_new_scan, test_ring_size).

### Look gate (Michael)
Proof on `claude/p864-proof`, `docs/proof/p864/`: the brace strips (zoom 0.75/1/2, own and enemy colours), the contact sheets (landscape, portrait), the fold-out GIFs, the same-scene sheet (hull frames only: the tool cannot show poses). Notes: at d08 the Spudder's mast faces the camera, so its tilt reads weakly; the Hubcar's pads read as grey blocks and its f0/f1 are close at zoom 1 (a chunkier variant is a model-only change).

### How to test it on the phone preview
1. Skirmish as Ironward; build a radar, then the Spudder (Vehicles tab).
2. Select it, tap DEPLOY, place the ghost on open ground and tap the check mark.
3. When it arrives it turns toward you, runs its outriggers out, sets its jacks down and lifts, and its mast starts up; then the Rigworks rises out of the dust.
4. Repeat as Facet with the Hubcar (pads down, settle, petals fan). Check both orientations.

🤖 Generated with [Claude Code](https://claude.com/claude-code)

https://claude.ai/code/session_01HjLrYKMjjMs7AmsBrr5vVf
