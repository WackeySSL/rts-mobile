# P882 proof pictures (missile bodies by heading)

Made with `tools/capture/projectile_capture.tscn` (P880), xvfb, opengl3, 2560x1440 (landscape) and
1440x2560 (portrait). Before = `origin/main` 03da091e3, after = work head `claude/p882-proj-frames-wt2`.
Left is before, right is after in every picture. Breaker and wildcatter only.

- `sheet-<breaker|wildcatter>.png`: four rows, centre 900x500 crop at native size: launch zoom 1.0,
  mid zoom 1.0, launch zoom 0.75, mid zoom 0.75.
- `crop2x-<case>-<launch|mid>-zoom100.png`: the missile at 2x (a 300x170 centre crop, nearest).
- `sheet-portrait-breaker.png`: one portrait run, launch and mid at zoom 1.0.

What this PR changes and does not change:
- Only the two missiles (`breaker_rocket`, `rocket`) get the new baked bodies. The shells (tank, heavy,
  turret, artillery and the guns) keep today's yellow pill until P886; the bomb comes in P887.
- The look is pending Michael's approval. No flame, trail or shadow yet (P883 to P885).
- The frame is picked by grid heading (16 headings) and the layer turns it only by the remainder. The 2:1
  projection stretches the grid remainder (at most 11.25 degrees) to at most about 22.5 degrees on the
  screen, so a missile can sit up to ~22.5 degrees off its frame's own heading. Known limit.
- The two runs are separate captures, so the exact tick of a "launch" shot can differ a little (the
  wildcatter launch before shows the squad's muzzle flash, the after shot is a moment later).
