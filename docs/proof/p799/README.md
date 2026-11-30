# Look study: P799 Heavy Yard roller shutter (Ironward) — gate: Michael

A draft for Michael to judge. The pictures were rendered through artgen from
`assets/art/models/fossil/vehicle_factory.tres`, with its door line
(`box hull iron 0 0.86 0.06 1.1 0.02 0.72`) swapped for the shutter. Nothing in the game changes:
the real frames need P797's `door` part (ADR 0060 §8) and land in P799 proper.

Five pictures in each file, left to right:
1. today: the plain dark door;
2. closed: the new hull, a segmented shutter under a steel drum below the team lintel;
3. f0: one third open, a lit strip along the floor;
4. f1: two thirds open;
5. f2: fully open, a dark hall behind.

- `p799-shutter-zoom1.png`: the whole building at zoom 1, Ironward's route colour.
- `p799-shutter-zoom2.png`: the same at zoom 2.
- `p799-shutter-door-zoom1-x3.png`: the door crop at zoom 1, scaled 3x (nearest), for viewing.

The recipe (ArtModel lines, door on the +y wall, 6 slats with a pitch of 0.1 from z 0.06 to 0.66):
- drum: `prism hull steel 0 0.9 0.66 1.12 0.12 0.12 axis=x sides=8`, with end plates
  `box hull iron ±0.57 0.9 0.64 0.03 0.14 0.14`;
- each slat that is still down (k = raised … 5, with z = 0.06 + 0.1k): a seam
  `box hull iron 0 0.86 z 1.1 0.02 0.02` and a slat `box hull concrete 0 0.86 z+0.02 1.1 0.02 0.08`;
- the opened part (raised = 2, 4 or 6 slats for f0, f1 and f2): the lit strip
  `box hull lamp 0 0.86 0.06 1.1 0.02 0.08` and the dark hall
  `box hull interior 0 0.86 0.14 1.1 0.02 (top of the opening − 0.14)`.
- The boxes never overlap: artgen's painter order put a backing plate over the lower slats in
  the first draft.

Resemblance screen: a sectional roller shutter under a drum is generic industrial building, and the
hall keeps the approved sawtooth hangar and team lintel. I found no likeness to C&C, Red Alert or
any other game.

## Shipped frames (P799 build, branch `claude/p799-heavy-yard-shutter` @ cbb6fb1d)
These are rendered from the committed `vehicle_factory_hull.svg` and `vehicle_factory_door_f0..f2.svg`,
with each door frame laid over the hull at the sheet's origins, as `BuildingDoors` draws it. Four
pictures, left to right: shut (the hull), f0, f1, f2.
- `p799-shutter-shipped-zoom1.png`: zoom 1.0.
- `p799-shutter-shipped-door-zoom1-x3.png`: the door crop at zoom 1.0, scaled 3x (nearest).

The building sprite is the same on a landscape and a portrait screen: the view turns the screen,
not the art. A live capture in both orientations, with the gate opening while a tank leaves, needs
P796's drive-out. Until then the gate never opens in a match.
