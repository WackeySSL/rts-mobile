# P656c2b ridge cast shadow (not for merge)

Michael, 2026-12-01: "shadow only". The real game at 2560 x 1440, with the same rig and views as the r3 proof (`scenes/dev/roads_capture.tscn`,
a capture-only copy, `--reveal`, the fog layer hidden). "Before" is main 8b8b331a; "after" is branch
claude/p656c2b-shadow.

- `crags-shadow-<before|after>-<pass|fort|mesa>-zoom-1.0.png`: the usual views.
- `crags-shadow-foot-zoom-1.0-before-after.png`: one ridge foot at zoom 1, before on the left and after on the right.
- `crags-shadow-<before|after>-band-zoom-2.5.png`, `crags-shadow-<before|after>-corner-zoom-4.0.png`: the band and the corner
  close-up.
- `crags-shadow-pieces.png`: the two shadow pieces, `nw` and `nw_w`, over a flat colour.

The sun of the bake casts towards +x, 0.8 tile per tile of height. The ridge's low edge step (0.27 tall) shades a band about
0.22 tile wide on the ground at its foot, on the sunny-side cliffs (se). The band's edge is ragged from the lip stones, and it
has a rounded end where the rock's corner is rounded.

Measured on the zoom-1 views, over the shaded texels: the mean luminance drops from 122 to 134 before to 82 to 93 after, a
darkening of 31 to 33 percent.

The Crags ground page stays at 408 rows of 512 (2 pieces, room for 186 on 6 shelves). The wall band stays at 464. It is
view-only: no sim, fog or occlusion change.
