# P825 whole fields: look gate (Michael)

Code: branch `claude/p825-whole-fields`. These are the real game drawing the fields itself, with
no overlay laid by a tool. Each field is one kind now: the side whose base is nearer owns it
(ADR 0061 §2, as amended 2026-12-01). Fog and HUD are off. Each shot is 1920x1080, landscape,
two ticks into the match.

**Cross match: `skirmish_kestrel_flats` (Ironward seat 1, top; Facet seat 2, bottom)**
- `kestrel_cross_seat1_z075.png` (zoom 0.75). Ironward's half:
  - its two home fields: gas with a wellhead (west) and oil with a pumpjack (east);
  - the middle pair (bottom of the picture): the oil field nearer Ironward and, far to the
    right, the salt field nearer Facet, with its brine intake. The gap between them is 20 tiles.
- `kestrel_cross_seat1_z100.png` (zoom 1): Ironward's Headquarters and its two home fields close
  up.
- `kestrel_cross_middle_z100.png` (zoom 1, the map centre): the middle pair at the two edges,
  with the empty ground between them.
- `kestrel_cross_seat2_z075.png` (zoom 0.75). Facet's half: its two home fields and its middle
  field are salt pans throughout, each with one intake; Ironward's middle oil field is at the top
  left.

**The seat swap: `skirmish_kestrel_flats_mirrored` (Facet seat 1, Ironward seat 2)**
- `kestrel_swapped_seat1_z075.png` and `kestrel_swapped_middle_z100.png`: the same views. The
  top half is now Facet's salt and the bottom half Ironward's oil.

**Mirror matches: unchanged**
- `kestrel_ironward_mirror_z075.png`: Ironward against Ironward. Every field is oil or gas, with
  a pumpjack or a wellhead.
- `kestrel_facet_mirror_z075.png`: Facet against Facet. Every field is salt, with an intake.

Made with `tools/field_shots.gd` (the P817 dev scene, kept out of the game repo):
`--scenario=<res> --zoom=<z> --centre=x,y --out=<png>`, under
`xvfb-run -a godot --rendering-driver opengl3 --resolution 1920x1080`.
