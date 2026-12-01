# P765 proof: combat smoke on the flipbooks (smoke only; the fireball comes in P773)

Code: branch `claude/p765-combat-smoke` at c5bfee287. In-game captures of the real main scene,
Compatibility renderer, under xvfb. A throwaway capture scene (not committed) fed synthetic events
to `EffectsLayer`; splash is dormant in the data. Each sheet shows ages of about 333, 1200 and
2200 ms of a 2600 ms burst (1600 ms for the dust).

- `*-a_splash1500-sheet.png`: a splash IMPACT r1500 among enemy tanks.
- `*-b_splash_mine1000-sheet.png`: a splash r1000 next to a mine blast r1000.
- `*-c_rupture-sheet.png`: a Deep Bore rupture with its crater.
- `*-d_death-sheet.png`: a vehicle death.
- `*-e_shell_dust-sheet.png`: a shell hit (dust).
- `flash-region-current.png`: the muzzle/impact flash as it is (8x). Its outline is part of the
  SVG art, so "flash without outline" is not in this row.

Landscape is 1280x720; portrait is 720x1280.
