# P656c2b round 5 (4b): Curlew Crags, small rocks on one-cell rock lines

Real game, 2560 x 1440, fog hidden, walls off (as in the game), `scenes/dev/roads_capture.tscn`.
Round 5 is claude/p656c2b-r2 at 4e59e048. The capture rig places its tanks by hand (no pathing);
in play no unit can stand on rock (rock cost 0).

- `crags-<r4|r5>-<pass|fort|mesa>-zoom-1.0.png`: round 4 and round 5 in the same three views.
- `crags-r5-fort-wall-zoom-2.5.png`: the walls round the fort's ore field, one cell wide, close up.
- `crags-r5-rock-band-zoom-2.5.png`: the long rock band at (20, 27), close up.

Round 5 = round 4 plus small outcrops (reach 0.25 tile, clearance still 0.2) where a large one does not
fit: a one-cell rock line has a small rock in every cell or beside it, spaced by hash (no rhythm), and
a scattered spot too tight for a large rock takes a small one. 5 large and 2 small shapes; 318 rocks
on Curlew Crags; the ground page stays at 408 rows of 512.
