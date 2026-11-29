# P754 burn points: look gate

- `markers.png`: the KRITISK (`dmg2`) picture of every building and the hull (d06) of every ground
  vehicle, from the P754 branch's sheets. Green crosses are the new `burn2` points (where the fire
  now burns); red are the `damage` points (where it burned before, and a vehicle's scar).
- `before_after.png`: the real game at 2x, six buildings (Ironward Turbine Hall, Headquarters,
  Refinery; Facet power, HQ, factory), back row SKADET (55 %), front row KRITISK (20 %), zoom 1.0
  per faction and 0.75 for all. Before = main (`7eb9f9a`), after = `claude/p754-burn-points`.
  - SKADET: before, a small fire and glow at one point; after, grey smoke only.
  - KRITISK: before, big fires on chimneys and roofs; after, two or three small fires on the
    broken walls and roof, with soot and sparks.

Not done: the check against P644b/c's baked `dmg2` PNGs. No baked dmg2 PNG is committed on any
branch (only 120 px recolour fixture crops), and this machine cannot bake. The pinned image needs
`mesa-vulkan-drivers` 25.2.8-0ubuntu0.24.04.5, which is not installed, and Pillow 12.3.0; 13.0.0 is
installed. The baked pictures use the same `ArtModel` and projection, so the points are expected to
land there as they do on the SVG `dmg2`; a bake machine has to confirm it.

Tools (developer only, never in the game):
- `tools/burn_shots.gd`: copy it to `scenes/dev/` with a one-node scene, then run
  `xvfb-run -a -s "-screen 0 2560x1440x24" godot --rendering-driver opengl3 --resolution 2560x1440 --path . res://scenes/dev/burn_shots.tscn -- --out=<dir> --tag=after`.
- `tools/markers.gd`: `godot --headless --path . -s proof/p754/tools/markers.gd -- <dir>`, one
  PNG per type.
