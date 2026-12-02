# P887: the falling bomb, a bomber run before and after

Stills from the battle scene (1280 x 720 window), Kestrel Flats, an Ironward Drillhead bomber
ordered onto a light tank. Each crop is 240 x 170 px around the target, shown at twice the size
(nearest neighbour). Left: before (the bomber's shot is the tracer line any hitscan shot draws).
Right: after (branch `claude/p887-bomb-body`): the baked bomb body of P881 falls from under the
bomber to the target over 450 ms. Rows: 67 ms and 267 ms after the release, at zoom 1 and 0.75.

| File | What it shows |
|---|---|
| `p887_bomber_run_sheet.png` | all four rows in one sheet |
| `p887_t1_zoom100.png`, `p887_t1_zoom075.png` | 67 ms after the release: the bomb just under the bomber |
| `p887_t4_zoom100.png`, `p887_t4_zoom075.png` | 267 ms after the release: the bomb mid-fall, 18 px above the ground |

Note: the bomb is hitscan in the sim, so the target is hit (and here destroyed) in the tick of the
release: its burst shows before the bomb lands. P887 changes only the drawing of the shot.

Proof only, not for merge. The shot script is not committed.
