# P656c2a round 2 (Michael's notes, 2026-11-29) - for the look check, not for merge

Same rig as round 1 (`scenes/dev/roads_capture.tscn`, real game, opengl3, 2560 x 1440 = base x 2,
landscape, fog hidden). PR head: claude/p656c2a-heron 1c1a45c.

1. Roads run the whole way: a grass cell beside sand drew the sand blend OVER the road, cutting it at
   every grass/sand edge. Now no blend or shore is drawn on a road cell. The fords are sand, so the
   road crosses them with its sand piece (`heron-ford-closeup-sheet.png`, zoom 2).
2. Rock and scrub read as blocked ground: Heron's own rock bases with 3-5 low boulders and scrub
   bases with 5-7 low shrubs (`heron-pieces-sheet-2.png`: standard on top, Heron below).
3. Water: a deeper blue with two lighter current lines a tile, unbroken down the river.

Files: `heron-svg-zoom-*.png` (today's SVG look) and `heron-roads-zoom-*.png` (the kit) at zoom 1,
0.75 and 2; `heron-look-sheet.png` and `heron-ford-closeup-sheet.png` side by side.

Finding: `finding-kestrel-standard-kit-zoom-1.0.png` - Kestrel Flats (the standard kit, no look):
rock is a flat brown band and scrub a flat olive patch on every standard-kit map today (the
2026-11-27 flat-sheet rule). Proposed as row P656c2s.

Help text (`terrain-roads`), for Michael to read:
- How to play list: "On Heron Fords paved roads with a yellow centre line wind across the grass and
  sand and through the fords. A road is only its look: units go no faster on it than beside it, and
  it blocks nothing"
- In-game help card "Roads": "On Heron Fords, paved roads cross the grass and sand and run through
  the fords. A road is only its look: units go no faster on it than beside it, and it blocks
  nothing."
