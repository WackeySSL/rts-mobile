# P766 craters and scorch from the baked sheet (not for merge)

The real game at 2560 x 1440 (landscape) and 1440 x 2560 (portrait), on Kestrel Flats, with the fog lifted.
A capture-only rig, not committed, lays these on open grass, as the game lays them:
- three craters of the art's radius (1.5 tiles: after P766 one each of the variants `crater_a`, `crater_b` and
  `crater_c`);
- one of a 1x1 building (0.5 tile) and one of a rupture (3 tiles);
- three mine scorches of a 1-tile blast.

"Before" is main eea621bb (`decals/crater.svg`); "after" is branch claude/p766-craters (`decals/craters.png`).

- `craters-<before|after>-<landscape|portrait>-zoom-<1.0|2.0>.png`: the shots.
- `craters-landscape-zoom-2.0-before-above-after-below.png` and `craters-portrait-zoom-1.0-before-left-after-right.png`:
  side by side.

Each crater covers the same ground as before (its ground circle at its radius). It is now a soot pit in a ring of
thrown earth with debris, in three variants picked by the building's id. The scorch is the sheet's shell scorch, a soft
dark dent. Draw calls are unchanged.
