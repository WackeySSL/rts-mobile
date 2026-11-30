# P816 brine field art: look gate (Michael)

Art: branch `claude/p816-brine-art` (no PR until Michael says yes).

- `fields_in_game.png`: the real game at zoom 1.0, 2x, landscape 2560x1440 and portrait 1440x2560.
  - The upper-right diagonal is today's oil field (full, half, dry).
  - The lower-left diagonal is the new brine field (full, half, dry), each with the brine intake in
    place of the wellhead.
  - The game does not draw brine yet (P817), so `tools/brine_shots.gd` lays the brine SVGs and the
    intake over those fields' oil art.
- `cells_and_props.png`: one cell of each stage over the ore earth at 2x (rows: oil, gas, brine), and
  the wellhead beside the brine intake, each with its shadow, on grass.

The look: a pale salt flat with pans of pale blue-green brine in raised white salt ridges. It steps
down as it dries: fewer, smaller pans, then a cracked crust with no brine. The intake is a white
ceramic well casing with a pale brine-green band, a pump head and a pipe into a brine trough. It has
no team colour.

Greyscale (the rule that every ground differs by 11 at 32 px): brine full 224, half 209, dry 197.
The only free band is above sand (185), so brine is the brightest ground. Michael asked the gas
crust to be duller in P105b, so this needs his eye.

Resemblance screen (web search, 2026-11-30):
- No RTS uses a lithium-brine field or brine pans in salt ridges.
- One near hit: Rise of Nations shows salt, one of its rare resources, as "a patch of cracked white
  ground". The dry stage is also a cracked white crust: that is what dry salt looks like, a generic
  real-world look.
- What is ours: the brine pans in raised salt ridges, the three stages and the intake.
- No C&C, Red Alert, StarCraft, Warcraft, Age of Empires, Company of Heroes or Dune resource look:
  their resources are tiberium, ore and gems, minerals, vespene gas, gold, wood, food and spice.
- No AI images and no web images: hand SVG from `tools/gen.py` and `tools/prop.py`, which are kept
  out of the game repo, as the other field art.
