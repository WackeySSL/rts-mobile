# ECO1s2v look proof: the artillery splash burst

Shots for the look gate of ECO1s2v (ADR 0064 section 8), from code head 09a489ee5 on
`claude/eco1s2v-splash-burst`. The burst is as wide as the damage circle: its side is twice
`IsoProjection.ellipse_px(radius).x`.

Splash is dormant in the shipped data (`splash_percent` 0, no weapon with a blast), so a throwaway
capture scene (not committed) fed `EffectsLayer` synthetic events on the `controls_test` map. No data
or sim file was changed. Enemies are revealed, the fog is off, and the camera zoom is 2. Each burst
is at 300 ms, about the middle of its 600 ms life.

- `landscape-splash-1500.png`: 1280x720. A shell with a 1 500 milli (1.5 tile) splash radius lands
  in the middle of four enemy tanks; the burst covers the cluster.
- `landscape-splash-vs-mine-1000.png`: 1280x720. On the left, a splash burst of radius 1 000. On
  the right, a mine blast of the same radius, which stays at its current size (half the circle's
  width). The comparison is for the separate question of whether the mine burst should also be full
  width.
- `portrait-splash-1500.png`: 720x1280, the same shell as the first shot.
