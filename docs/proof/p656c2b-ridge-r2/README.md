# P656c2b ridge route, proof round 2 (not for merge)

Real game, 2560 x 1440, `scenes/dev/roads_capture.tscn` (a capture-only copy): tanks off the rock, two north
of the long band and two south, and a dev-only `--reveal` that lifts the fog for player 1 (FogGrid.reveal)
so every ridge shows raised. Fog layer hidden on screen. Branch claude/p656c2b-ridge.

- `crags-ridge-r2-band-units-zoom-2.5.png`: the 4-wide band at (17, 27): edge step, crest with two spines;
  the tanks behind it are silhouettes, the one in front is drawn normally.
- `crags-ridge-r2-<pass|fort|mesa>-zoom-1.0.png`: the usual views; conifers on the scrub cells, darker grass.
- `crags-ridge-r2-pieces.png`: tops (L0, L1, crest masks), faces per drop (l0, l1, l2, l2o), a rim; the 6 conifers.

Height by distance to the rock's edge: the edge cells are a low step with a scree foot, a cell one in is the
middle step, and the crest is where no neighbour lies farther in, so a 4-wide band peaks along its middle
two rows and a 1-2-wide line stays a low step. Wall band: 420 rows of 640.
