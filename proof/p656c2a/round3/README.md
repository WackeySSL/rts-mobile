# P656c2a round 3 (Michael's notes, 2026-11-29 ~18:55Z) - for the look check, not for merge

Same rig (`scenes/dev/roads_capture.tscn`, real game, opengl3, 2560 x 1440 = base x 2, landscape, fog
hidden). PR heads: claude/p656g-edges (the edge work, standard kit) and claude/p656c2a-heron (Heron).

1. Rock patches: soft corners, uneven sides. Each rock cell now has an edge piece toward the land
   beside it (grass, sand or scrub): the land's ground laid 0.04 to 0.18 tile into the rock cell, the
   depth wandering along the side, outer corners rounded. At most 35 % of a rock cell is covered (the
   worst piece 29 %), so rock still reads as blocked ground. `sheet-heron-rock-closeup.png`.
2. The water's edge takes the colour of the land it meets: a sand bank against sand, a grass-toned bank
   against grass and scrub; the thin dark waterline stays. `sheet-heron-sand-shore-closeup.png`.
3. The standard kit gets both too (P656g, Kestrel Flats shown before and after):
   `sheet-standard-kestrel-rock.png`, `sheet-standard-kestrel-shore.png`. Its boulders and shrubs are
   P656c2s, next.

Roads, deeper water and the help text are as in round 2.
