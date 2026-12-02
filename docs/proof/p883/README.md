# P883 proof: hot exhaust behind the missiles

Captured with `tools/capture/projectile_capture.tscn` under xvfb (opengl3), 2560x1440 landscape
and one 1440x2560 portrait breaker run, after a re-import at each head.

Heads: origin/main 03da091e3 (the yellow-and-blue pill rockets), P882 75cb7e09f (baked bodies, no
exhaust), P883 (the branch `claude/p883-exhaust-wt`: body plus exhaust).

- `sheet-<case>-<phase>-zoom<100|075>.png`: three columns, main | P882 | P883, an 800x500 window around the missile.
- `crop2x-<case>-mid-zoom<100|075>.png`: 2x crops of the missile at mid flight, same three columns.
- `portrait-*` and `sheet-portrait-*`: the portrait breaker run.
- `p883-*.png`: the full P883 frames.

How it reads (honestly): the white-yellow core and short flame are clearly visible at zoom 1 and still
at 0.75, and they point the right way at the observed headings. The orange halo is faint on the
olive grass (the wildcatter's case): additive orange on mid-green-brown adds little contrast, so the
exhaust reads mostly as the white-yellow flame, with a soft warm rim, not a glow. The flame is small
(12 to 13 px); it flickers with match time. Look pending Michael's approval; sizes and alphas are in
`data/life_settings.tres` (`proj_flame`, `proj_core`, `proj_halo`).
