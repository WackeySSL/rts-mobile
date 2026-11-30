# ECO1s2v round 2: the mine burst at full width

Michael (2026-11-30): the mine burst shows the whole damage zone. Code head 648480016 on
`claude/eco1s2v-splash-burst`: `_add_mine_blast` now takes twice `IsoProjection.ellipse_px(radius).x`,
as the splash burst does.

- Before: `../landscape-splash-vs-mine-1000.png`. The splash is at full width on the left, the
  mine at today's half width on the right.
- After: `after-landscape-splash-vs-mine-1000.png` (1280x720) and
  `after-portrait-splash-vs-mine-1000.png` (720x1280). Both bursts have radius 1 000 and the same
  full width.

The art is still today's flat burst. Michael said no to it for the splash ("too cartoon-like"). The
realistic look of every BURST (splash, mine, rupture, flyer crash) is planned in P765 (explosion
smoke flipbook) and P773 (the fireball shader), so no shot of a realistic burst exists yet. Capture
setup as in `../README.md`.
