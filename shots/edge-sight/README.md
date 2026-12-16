# Row 241a: sight up a cliff (sight_up_tiles = 3)

Generated Skirmish, kestrel_flats seed 12345, fog on. A harvester is ordered to the low tile (6, 43)
right under a cliff; camera at zoom 1 just above it. 2424x1080 (sideways) and 1080x2424 (upright).
Both trees have #1265's relief fix applied locally (cherry-picked, not in either branch).

- before/ = main ca57d37 + #1265: the cliff and the plateau behind it stay black.
- after/  = claude/p241a-edge-sight 6f5d165 + #1265: the cliff face and the plateau's first cells
  show, so the player sees why the ground ends there.
