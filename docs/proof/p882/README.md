# P882 proof pictures (projectile frames by heading)

Made with `tools/capture/projectile_capture.tscn` (P880), xvfb, opengl3, 2560x1440 (landscape) and
1440x2560 (portrait). Before = `origin/main` 03da091e3, after = work head `claude/p882-proj-frames-wt`.
Left is before, right is after in every picture.

- `sheet-<case>.png`: cases breaker, wildcatter, tank, heavy, artillery, turret. Four rows, centre
  900x500 crop at native size: launch zoom 1.0, mid zoom 1.0, launch zoom 0.75, mid zoom 0.75.
- `crop2x-<case>-<launch|mid>-zoom100.png`: the shot at 4x of a 240x140 centre crop (the missile or shell).
- `sheet-portrait-<breaker|tank>-<launch|mid>.png`: portrait run at zoom 1.0.

A bomb in flight is not shown: the bombers are hitscan weapons in the sim, so there is no bomb
projectile to draw. The falling bomb is P887; the `bomb` frames are on the effects page already and
nothing draws them yet. Nothing here is faked.

What reads differently (for Michael's look check; the look is pending approval):
- The missile is lit grey with dark fins and nose, no outline and no flame (exhaust is P883). It is a
  little shorter than the old 36 px rocket (29 px frame).
- The tank and artillery shells are about half the area of the old yellow pill. The tank shell is dark
  grey and low contrast on grass; the artillery shell is olive and close to the grass colour at zoom 0.75.
  A bigger `proj_px` or the hot streak of P886 would help; both are data or a later row.
- Heading: the frame follows the 16 headings of the move; no anchor jitter seen between launch and mid.
