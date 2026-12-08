# P687e proof: one soft blob per footprint for lifted buildings' shadows

A proof only (no PR): the code PR comes after Michael's yes. The page pins in `tests/view/` are not
moved on this branch, so `test_page_classes` and `test_mission_only_sheets` fail on their pins here.

## What it does

- A relief map's bake (one with a band) adds three blobs to `PAGE_SORTED`, one per footprint (1, 2,
  3), at `SORTED_SHADOW_FACTOR` 0.375 (`IsoAtlas` art id `_shadow_blob`, `ShadowBlob`).
- Each blob is the mean of the shadows of the match's buildings of that footprint, aligned at
  their origins, with its peak as dark as theirs (0.35). So it has the class's size, place and
  darkness, but no one building's shape.
- A lifted building's shadow (`BuildingLayer._lift_entry`) shows its footprint's blob, so it keeps
  the sorted batch. A low building keeps its own shadow, and flat maps are unchanged.

## The shots

The Highland showcase, not Curlew Crags: Curlew Crags has no relief (no `heights`), so no building
can stand lifted there. Six buildings stand on high cells near the centre, fog off, paused:

- Derrick League: turret (1), barracks (2), vehicle factory (3), the factory at hard damage (20 % hp).
- Lumen Accord: defence (1), power (2), factory (3).

| Sheet | Contents |
|---|---|
| `p687e-blob-z1.png` | Zoom 1, all six: before (each building's own shadow) and blob. |
| `p687e-blob-z2.png` | Zoom 2, Derrick League on top and Lumen Accord below: before and blob. |

What changes: the footprint shadow under each building reads the same. The long cast tails of tall
parts are gone with the blob: the power plant's windmills, the defences' gun barrels, the chimneys.

## Draw calls (the same frame, perf monitor; no timing)

| Shot | Before | Blob |
|---|---|---|
| zoom 1, all six | 37 | 25 |
| zoom 2, each faction | 37 | 25 |

So about 2 calls per lifted building, as for the rigs (P687d).

## Page fit (sorted page rows, standard kit's band; effective budget 3544)

| Class | P687d (rigs only) | + blobs |
|---|---|---|
| relief cross | 3422 | 3425 |
| relief Derrick mirror | 3448 | 3449 |
| relief Lumen mirror | 3367 | 3373 |
| relief cross, crags look | 3460 | 3461 |
| mission, every sheet | 3507 | 3532 |
| mission c2m6 | 3443 | 3445 |
| kit room cross / Derrick / Lumen / every-sheet mission | 590 / 564 / 645 / 505 | 587 / 563 / 639 / 480 |

For comparison, a per-building sorted copy at 0.375 gives cross 3499, crags cross 3532 and the
every-sheet mission class 3576 (over), so it needs ADR 0036 §15's 3840 exception.

## Reproduce

```
xvfb-run -a -s "-screen 0 2000x2000x24" godot --rendering-driver opengl3 --resolution 1920x1080 \
  --path . res://tools/capture/blob_shadow_capture.tscn -- --out=<dir> --zoom=1
```
