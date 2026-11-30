# Look study: P798 Motor Hall sliding-slat gate (Facet) — gate: Michael

A draft for Michael to judge. It was rendered through artgen, using the `door` part from P799
(branch `claude/p799-heavy-yard-shutter`), from `assets/art/models/renew/renew_factory.tres` with
the gate lines added. Nothing in the game changes.

Five pictures in each file, left to right:
1. today: the graphite door with three titanium slats;
2. shut: the new hull, the same door with a titanium seam down its middle, so it reads as two
   leaves;
3. f0: the leaves slid a third of the way into the walls, a dark hall behind and a mint guide
   strip along the floor of the opening;
4. f1: two thirds open;
5. f2: fully open.

- `p798-slats-zoom1.png`: the whole building at zoom 1, in Facet's route colour.
- `p798-slats-zoom2.png`: the same at zoom 2.
- `p798-slats-door-zoom1-x3.png`: the door crop at zoom 1, scaled 3x (nearest), for viewing.

The recipe:
- The hull keeps the shut gate and gets the seam
  `box hull titanium 0 0.99 0.06 0.02 0.02 0.72`.
- The `door` part is six columns of 0.15, three a side, from the middle out. Each column is a mint
  strip `box door mint x 1.0 0.06 0.15 0.02 0.06` and a dark hall `box door interior x 1.0 0.12 0.15
  0.02 0.66`, `group=c1` to `c3`.
- `door 3`: f0 hides c2 and c3, f1 hides c3, f2 shows all. The door frame is drawn over the hull,
  so the opened columns cover the leaves there: the leaves seem to slide out into the walls.
- The door plane is at y 1.0, which is 1.0 tile behind the exit cell's centre (`door_depth_milli`
  1000).

Resemblance screen: a two-leaf sliding hangar gate is generic industry. The hall keeps its approved
look. I found no likeness to C&C, Red Alert or any other game.
