# P656c2b ridge route, proof round 1 (not for merge)

Real game, 2560 x 1440, `scenes/dev/roads_capture.tscn` with its tanks moved off rock: two north of the
long band at (16, 25) and (19, 25), two south of it. Fog hidden on screen. Branch claude/p656c2b-ridge.

- `crags-ridge-r1-band-units-zoom-2.5.png`: the band at (17, 27) close up. The two tanks behind it are
  drawn as silhouettes; the one in front is drawn normally.
- `crags-ridge-r1-<pass|fort|mesa>-zoom-1.0.png`: the three usual views.
- `crags-ridge-r1-pieces.png`: the baked pieces: 6 tops with a crest, faces se in 3 variants, sw, s and a rim.

What reads: real height, steep grooved grey faces lit and dark, and units hidden behind rock.
What does not, yet:
- It is a flat-topped mesa, not a ridgeline. Each cell is a prism with vertical faces on its cell edges,
  so the outline follows the grid, and each cell's crest is a heap of its own, so the band reads as
  rocks dotted on a plateau.
- Walls show by the local player's fog (ADR 0053 A6): rock never seen stays flat, so only the rock near
  the tanks is raised in these shots. In play, a ridge appears only once a unit has seen it.
