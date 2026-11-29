# Unit selection marker: options for Michael (2026-11-29)

Real-game shots from `scenes/dev/unit_marker_shots.tscn` (dev tool; the options are drawn by
`scenes/dev/marker_preview.gd` over the real rigs, the shipped Ring is hidden for A-C and is not
changed). Window 2560x1440 (deviceScaleFactor 2 of the 1280x720 base), plus one 1440x2560
portrait shot. Each match is one faction's own units: a lone tank and a group of six (two squads,
light tank, heavy tank, artillery, tanker) on grass, sand and the dark oil-field ground, at zoom
1.0 and the farthest zoom 0.75.

| Sheet | Content |
|---|---|
| `sheet-overview.png` | Before, A, B, C side by side, both factions, grass, zoom 1.0 |
| `sheet-frame.png` | Before vs A: the buildings' four screen brackets round the silhouette box |
| `sheet-arcs.png` | Before vs B: four arcs with gaps on the 2:1 ground ellipse |
| `sheet-ticks.png` | Before vs C: an L-tick at each corner of a 2:1 ground diamond |

All options use the HUD's stroke: 2 dp white on a 1 dp dark edge (#1C2127), constant on screen at
every zoom, sized from the unit's drawn footprint (`RingSize.footprint_px`) plus 4 dp.

Rebuild:

```
xvfb-run -a -s "-screen 0 2560x1440x24" godot --rendering-driver opengl3 --resolution 2560x1440 \
  --path . res://scenes/dev/unit_marker_shots.tscn -- --out=<shots>
xvfb-run -a -s "-screen 0 1440x2560x24" godot --rendering-driver opengl3 --resolution 1440x2560 \
  --path . res://scenes/dev/unit_marker_shots.tscn -- --out=<shots> --portrait
python3 docs/proof/unit-marker/make_sheets.py <shots> docs/proof/unit-marker
```

## What looks odd today

Not a size, squash, offset or z bug: the ring is a correct 2:1 ellipse, centred on the ground point,
at z 3 under the sprites. It is the design of P651 (`RingSize`):

- The band is baked into `selection_ellipse.svg` at r/6 (12 px white + 4 px dark each side on a
  72 px radius) and scales with the ring. A heavy tank's ring has a semi-axis of 50 px and a band of
  14 px at zoom 1; a squad's 27 px and 7.6 px. The bars and the building frame use 2 dp. The ring
  is four to seven times heavier than every other stroke on the battlefield.
- To clear the hull's widest frame over all 16 headings, the semi-axis is the footprint plus 4 dp,
  divided by 0.86: vehicles get ellipses 1.5-1.75 tiles wide, so a group's rings overlap into one
  white chain, and the lone tank sits on a "rubber tyre".
- The band scales with the world, so it shrinks at zoom 0.75 while the bars do not.

A plain fix (a thin 2 dp ellipse) would remove most of the oddness, but it is visually option B
without gaps.

## Legal screen

- **A (building frame on units)**: closest to Command & Conquer / Red Alert, whose units are
  selected with corner brackets round the unit plus a health bar above it. Together with our bar
  above the unit, this is the combination the CLAUDE.md legal rule warns about. Ours already uses it
  on buildings; putting it on units too makes the whole battlefield read like C&C. Not recommended.
- **B (segmented ground ring)**: a ground ring is the genre's generic marker (StarCraft, Age of
  Empires, Warcraft III and most modern RTS use a full ellipse; several use dashed ones). Generic,
  not a copy of one game. Ours by the four-gap layout on the iso axes, the 2 dp white-on-dark HUD
  stroke and the footprint sizing.
- **C (ground diamond ticks)**: no well-known RTS uses L-ticks at the corners of an iso ground
  diamond. It follows our own iso tile grid (the diamond is the tile shape) and our building
  bracket idea, so it ties units and buildings together without C&C's screen-space brackets. The
  most "ours" of the three.
